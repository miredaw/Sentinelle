import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/material.dart';

import '../../services/geo/projection.dart';
import '../../services/geo/world_atlas.dart';
import '../../theme.dart';

/// One selectable location on the map.
class MapNode {
  const MapNode({
    required this.id,
    required this.coords,
    required this.label,
    this.name = '',
    this.cc = '',
    this.ping,
    this.load = 0,
    this.offline = false,
    this.dimmed = false,
    this.subtitle = '',
  });

  final Object id;
  final LonLat coords;

  /// Short place name drawn beside the node when labels are on. Kept short on
  /// purpose — this is 9.5px type sitting on top of the coastline.
  final String label;

  /// What the config is actually called, for the tooltip. The pin label is a
  /// place; this is the thing the user picked it by.
  final String name;
  final String cc;

  /// Round-trip latency in ms; null when never measured, negative when it
  /// failed.
  final int? ping;

  /// 0-100. Above 75 the node paints amber, matching the mockup's "busy".
  final int load;
  final bool offline;

  /// Filtered out by search: drawn faint and not clickable.
  final bool dimmed;
  final String subtitle;

  bool get busy => load > 75;
}

/// Keeps [world] covering [region] as the viewport is panned.
///
/// Separated out because getting it wrong is invisible until someone drags:
/// clamping against the whole box rather than the padded region meant a world
/// fitted into the band above the phone's sheet was shorter than the box, hit
/// the "centre it" branch, and jumped down the screen the instant it was
/// touched — leaving a gap along the top.
Offset clampPanToRegion({
  required Offset pan,
  required double k,
  required Rect world,
  required Rect region,
}) {
  double axis(double value, double left, double extent, double min, double max) {
    final scaledLeft = left * k;
    final scaledExtent = extent * k;
    final span = max - min;
    if (scaledExtent <= span) {
      // Smaller than the region: hold it centred rather than let it wander.
      return min + (span - scaledExtent) / 2 - scaledLeft;
    }
    // Leading edge no further in than the region's start, trailing edge no
    // further out than its end.
    return value.clamp(max - (scaledLeft + scaledExtent), min - scaledLeft);
  }

  return Offset(
    axis(pan.dx, world.left, world.width, region.left, region.right),
    axis(pan.dy, world.top, world.height, region.top, region.bottom),
  );
}

/// How the connection line should read.
enum ArcState {
  /// No line.
  none,

  /// Drawn, but this is only a selection — the tunnel is not up.
  selected,

  /// Amber and pulsing.
  connecting,

  /// Solid accent with a travelling packet.
  connected,
}

/// The animated world map shared by the location picker and the connect page.
///
/// Everything is painted rather than composed from widgets: at 7x zoom with a
/// spinning ring, a travelling packet and per-node ping rings, a widget per
/// marker would rebuild the tree on every frame. Painting also makes the
/// counter-scaling trivial — markers are drawn at a fixed pixel size no matter
/// what the zoom is, exactly like the mockup's `1/k` radii.
class MapCanvas extends StatefulWidget {
  const MapCanvas({
    super.key,
    required this.nodes,
    this.home,
    this.selectedId,
    this.onSelect,
    this.onNodeTap,
    this.arc = ArcState.none,
    this.showLabels = false,
    this.interactive = true,
    this.showZoomControls = false,
    this.showTooltip = true,
    this.focus,
    this.zoomExtra = 1.0,
    this.padding = EdgeInsets.zero,
    this.flyToSelection = false,
    this.followConnection = false,
    this.focusY = 0.5,
    this.cover = false,
    this.maxCrop = 0.0,
    this.fitPoints = const [],
  });

  final List<MapNode> nodes;

  /// The user's own location, drawn as the blue "YOU" marker and used as the
  /// origin of the connection arc. Null hides it and the arc.
  final LonLat? home;

  final Object? selectedId;
  final ValueChanged<Object>? onSelect;

  /// Fired in addition to [onSelect] when an already-selected node is tapped,
  /// which the picker uses as "connect".
  final ValueChanged<Object>? onNodeTap;

  final ArcState arc;
  final bool showLabels;
  final bool interactive;
  final bool showZoomControls;
  final bool showTooltip;

  /// Crops to a region instead of fitting the whole world.
  final LonLat? focus;
  final double zoomExtra;

  /// Fill the box and crop, rather than letterbox the whole world.
  final bool cover;

  /// How much of the world's width may be cropped so the map fills its pane
  /// instead of sitting in it as a strip. 0 letterboxes the whole world.
  final double maxCrop;

  final EdgeInsets padding;

  /// Points the initial view must contain — normally the user plus every
  /// location they have.
  ///
  /// When set, this replaces [cover]/[focus]/[zoomExtra] as the way the phone
  /// map is framed. Those three derive the scale from the viewport's aspect
  /// ratio, so the same account framed the world differently on every handset;
  /// framing the data instead makes the result depend on the account alone.
  /// See [NaturalEarth.fitPoints].
  final List<LonLat> fitPoints;

  /// Eases the viewport so home and the selected node are both in frame.
  final bool flyToSelection;

  /// Moves in on the route while a connection is being made and back out when
  /// it ends.
  final bool followConnection;

  /// How far down the box a flight ends up centred. Less than half where
  /// panels cover the bottom.
  final double focusY;

  @override
  State<MapCanvas> createState() => _MapCanvasState();
}

class _MapCanvasState extends State<MapCanvas> with TickerProviderStateMixin {
  /// One clock for every looping animation. 72 s divides evenly by the ping
  /// (3 s), packet (2.4 s) and spin (9 s) periods, so nothing jumps when it
  /// wraps.
  static const _clockSeconds = 72;

  late final AnimationController _clock;
  late final AnimationController _intro;
  late final AnimationController _arc;

  /// The wave that runs out from a server the moment it is reached.
  late final AnimationController _burst;

  /// Viewport transform applied on top of the fitted projection.
  double _k = 1;
  Offset _pan = Offset.zero;

  // Gesture bookkeeping.
  double _startK = 1;
  Offset _startPan = Offset.zero;
  Offset _startFocal = Offset.zero;

  AnimationController? _fly;
  Object? _hoverId;
  Size _size = Size.zero;
  NaturalEarth? _base;

  static const _minK = 1.0;
  static const _maxK = 7.0;

  @override
  void initState() {
    super.initState();
    _clock = AnimationController(
      vsync: this,
      duration: const Duration(seconds: _clockSeconds),
    )..repeat();
    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..forward();
    _arc = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _burst = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
      value: 1,
    );
    if (widget.arc != ArcState.none) _arc.forward();
  }

  @override
  void didUpdateWidget(covariant MapCanvas old) {
    super.didUpdateWidget(old);
    if (old.maxCrop != widget.maxCrop ||
        old.cover != widget.cover ||
        old.zoomExtra != widget.zoomExtra ||
        old.focus != widget.focus ||
        old.padding != widget.padding ||
        !listEquals(old.fitPoints, widget.fitPoints)) {
      _base = null;
    }
    final changed = old.selectedId != widget.selectedId;
    if (changed || old.arc != widget.arc) {
      if (widget.arc == ArcState.none) {
        _arc.value = 0;
      } else {
        _arc.forward(from: 0);
      }
    }
    if (changed && widget.flyToSelection) _flyToSelection();
    if (old.arc != widget.arc) {
      if (widget.arc == ArcState.connected) _burst.forward(from: 0);
      if (widget.followConnection) {
        final going = widget.arc == ArcState.connecting ||
            widget.arc == ArcState.connected;
        final was = old.arc == ArcState.connecting ||
            old.arc == ArcState.connected;
        if (going && !was) _flyToSelection();
        if (was && !going) _resetView();
      }
    } else if (changed &&
        widget.followConnection &&
        widget.arc == ArcState.connected) {
      _flyToSelection();
    }
  }

  @override
  void dispose() {
    _fly?.dispose();
    _arc.dispose();
    _burst.dispose();
    _intro.dispose();
    _clock.dispose();
    super.dispose();
  }

  bool get _reducedMotion =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  NaturalEarth get _projection => _base ??= widget.fitPoints.isEmpty
      ? NaturalEarth.fit(
          _size,
          padding: widget.padding,
          extra: widget.zoomExtra,
          focus: widget.focus,
          cover: widget.cover,
          maxCrop: widget.maxCrop,
        )
      : NaturalEarth.fitPoints(
          _size,
          widget.fitPoints,
          padding: widget.padding,
        );

  Offset _toScreen(LonLat p) => _projection.projectPoint(p) * _k + _pan;

  // ── Viewport ───────────────────────────────────────────────────────────────

  /// Keeps the map covering the viewport, so panning can never reveal a void.
  ///
  /// Clamped against the *drawn world*, not the box: a `cover` fit already
  /// overflows the viewport at k = 1, and clamping to `size * (k - 1)` pinned
  /// the phone map in place even though there was map either side of it. When
  /// an axis really is smaller than the viewport the map is centred on it
  /// instead, so it can never drift into black space.
  Offset _clampPan(Offset pan, double k) {
    if (_size.isEmpty) return pan;
    final world = _projection.screenBounds;

    // The region the map is meant to fill. With a bottom padding — the phone
    // picker fits the world into the band above its sheet — that is *not* the
    // whole box, and clamping against the whole box was the bug: the world is
    // shorter than the viewport, so the "centre it" branch below yanked the
    // map down into the middle of the screen the instant it was touched,
    // leaving a gap along the top.
    final region = Rect.fromLTRB(
      widget.padding.left,
      widget.padding.top,
      _size.width - widget.padding.right,
      _size.height - widget.padding.bottom,
    );

    return clampPanToRegion(pan: pan, k: k, world: world, region: region);
  }

  void _setView(double k, Offset pan) {
    final nk = k.clamp(_minK, _maxK);
    setState(() {
      _k = nk;
      _pan = _clampPan(pan, nk);
    });
  }

  void _zoomBy(double factor, [Offset? about]) {
    final anchor = about ?? Offset(_size.width / 2, _size.height / 2);
    final nk = (_k * factor).clamp(_minK, _maxK);
    if (nk == _k) return;
    // Hold the anchor point still: the scene point under it must not move.
    final scene = (anchor - _pan) / _k;
    _setView(nk, anchor - scene * nk);
  }

  void _resetView() {
    _fly?.stop();
    _animateTo(1, Offset.zero);
  }

  void _animateTo(double k, Offset pan) {
    _fly?.dispose();
    final fromK = _k, fromPan = _pan;
    final toPan = _clampPan(pan, k);
    if (_reducedMotion) {
      _setView(k, toPan);
      _fly = null;
      return;
    }
    final c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    final curve = CurvedAnimation(parent: c, curve: Curves.easeInOutCubic);
    curve.addListener(() {
      final t = curve.value;
      setState(() {
        _k = fromK + (k - fromK) * t;
        _pan = Offset.lerp(fromPan, toPan, t)!;
      });
    });
    c.forward().whenComplete(() {
      if (!identical(_fly, c)) return;
      _fly = null;
      c.dispose();
    });
    _fly = c;
  }

  void _flyToSelection() {
    final node = _selected;
    if (node == null || _size.isEmpty) return;
    final base = _projection;
    final b = base.projectPoint(node.coords);
    final a = widget.home == null ? b : base.projectPoint(widget.home!);
    final span = math.max((a.dx - b.dx).abs(), (a.dy - b.dy).abs());
    final k = span <= 1
        ? 2.4
        : (math.min(_size.width, _size.height) * 0.5 / span)
            .clamp(_minK, 2.6)
            .toDouble();
    final centre = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
    _animateTo(
      k,
      Offset(_size.width / 2, _size.height * widget.focusY) - centre * k,
    );
  }

  MapNode? get _selected {
    for (final n in widget.nodes) {
      if (n.id == widget.selectedId) return n;
    }
    return null;
  }

  // ── Hit testing ────────────────────────────────────────────────────────────

  MapNode? _nodeAt(Offset local) {
    MapNode? best;
    var bestD = 18.0;
    for (final n in widget.nodes) {
      if (n.dimmed) continue;
      final d = (_toScreen(n.coords) - local).distance;
      if (d < bestD) {
        bestD = d;
        best = n;
      }
    }
    return best;
  }

  void _handleTap(Offset local) {
    final n = _nodeAt(local);
    if (n == null) return;
    if (n.id == widget.selectedId) {
      widget.onNodeTap?.call(n.id);
    } else {
      widget.onSelect?.call(n.id);
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        if (size != _size) {
          _size = size;
          _base = null;
        }

        // The land is thousands of points and rarely moves, so it is kept
        // apart from what is redrawn on every frame.
        final land = RepaintBoundary(
          child: AnimatedBuilder(
            animation: _intro,
            builder: (context, _) => CustomPaint(
              size: Size.infinite,
              painter: _LandPainter(
                projection: _projection,
                k: _k,
                pan: _pan,
                intro: _intro.value,
                reducedMotion: _reducedMotion,
                soft: !widget.cover,
                colours: (VeilColors.bg, VeilColors.land, VeilColors.tint(1)),
              ),
            ),
          ),
        );

        final overlay = RepaintBoundary(
          child: AnimatedBuilder(
            animation: Listenable.merge([_clock, _arc, _burst]),
            builder: (context, _) => CustomPaint(
              size: Size.infinite,
              painter: _MapPainter(
                projection: _projection,
                k: _k,
                pan: _pan,
                nodes: widget.nodes,
                home: widget.home,
                selectedId: widget.selectedId,
                hoverId: _hoverId,
                arcState: widget.arc,
                arcProgress: _arc.value,
                showLabels: widget.showLabels,
                clockMs: _clock.value * _clockSeconds * 1000,
                burst: _burst.value,
                reducedMotion: _reducedMotion,
              ),
            ),
          ),
        );
        Widget canvas = Stack(fit: StackFit.expand, children: [land, overlay]);

        canvas = MouseRegion(
          onHover: widget.showTooltip
              ? (e) {
                  final n = _nodeAt(e.localPosition);
                  if (n?.id != _hoverId) setState(() => _hoverId = n?.id);
                }
              : null,
          onExit: (_) {
            if (_hoverId != null) setState(() => _hoverId = null);
          },
          cursor: _hoverId != null
              ? SystemMouseCursors.click
              : (widget.interactive
                  ? SystemMouseCursors.grab
                  : MouseCursor.defer),
          child: canvas,
        );

        if (widget.interactive) {
          canvas = Listener(
            onPointerSignal: (e) {
              if (e is PointerScrollEvent) {
                _zoomBy(e.scrollDelta.dy < 0 ? 1.18 : 1 / 1.18,
                    e.localPosition);
              }
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => _handleTap(d.localPosition),
              onScaleStart: (d) {
                _fly?.stop();
                _startK = _k;
                _startPan = _pan;
                _startFocal = d.localFocalPoint;
              },
              onScaleUpdate: (d) {
                final nk = (_startK * d.scale).clamp(_minK, _maxK);
                // Scale about the gesture's focal point, then apply the drag.
                final scene = (_startFocal - _startPan) / _startK;
                _setView(nk, d.localFocalPoint - scene * nk);
              },
              child: canvas,
            ),
          );
        } else {
          canvas = GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => _handleTap(d.localPosition),
            child: canvas,
          );
        }

        final hovered = _hoverId == null
            ? null
            : widget.nodes.where((n) => n.id == _hoverId).firstOrNull;

        return ClipRect(
          child: Stack(
            children: [
              Positioned.fill(child: canvas),
              if (hovered != null && widget.showTooltip)
                MapTooltip(node: hovered, at: _toScreen(hovered.coords)),
              if (widget.showZoomControls && widget.interactive)
                Positioned(
                  top: 14,
                  right: 14,
                  child: _ZoomStack(
                    onIn: () => _zoomBy(1.5),
                    onOut: () => _zoomBy(1 / 1.5),
                    onReset: _resetView,
                    canOut: _k > _minK + 0.01,
                    canIn: _k < _maxK - 0.01,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

// ── Painter ──────────────────────────────────────────────────────────────────

class _LandPainter extends CustomPainter {
  _LandPainter({
    required this.projection,
    required this.k,
    required this.pan,
    required this.intro,
    required this.reducedMotion,
    required this.soft,
    required this.colours,
  });

  final NaturalEarth projection;
  final double k;
  final Offset pan;
  final double intro;
  final bool reducedMotion;

  /// Lets the map run out into the page instead of ending at a hard edge.
  final bool soft;

  /// Only compared, so a change of theme repaints.
  final Object colours;

  Offset _p(LonLat c) => projection.projectPoint(c) * k + pan;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.clipRect(box);
    if (soft) {
      canvas.saveLayer(box, Paint());
    } else {
      canvas.drawRect(box, Paint()..color = VeilColors.bg);
    }

    // The world is fitted to the landmasses, so the equator is wider than the
    // frame. Clipping the graticule and land to the globe keeps low-latitude
    // meridians from running off as straight lines across the whole canvas.
    final sphere = Path()
      ..addPolygon([for (final c in sphereOutline()) _p(c)], true);
    canvas.save();
    canvas.clipPath(sphere);
    _paintGraticule(canvas);
    _paintLand(canvas);
    canvas.restore();

    if (!soft) return;
    for (final (from, to, edge) in [
      (Alignment.centerLeft, Alignment.centerRight, 0.09),
      (Alignment.topCenter, Alignment.bottomCenter, 0.12),
    ]) {
      canvas.drawRect(
        box,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = LinearGradient(
            begin: from,
            end: to,
            colors: const [
              Color(0x00000000), Color(0xFF000000),
              Color(0xFF000000), Color(0x00000000),
            ],
            stops: [0, edge, 1 - edge, 1],
          ).createShader(box),
      );
    }
    canvas.restore();
  }

  void _paintGraticule(Canvas canvas) {
    final grid = Paint()
      ..color = VeilColors.tint(0.035)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5;
    for (final line in graticule()) {
      final path = Path();
      var f = true;
      for (final c in line) {
        final o = _p(c);
        f ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
        f = false;
      }
      canvas.drawPath(path, grid);
    }
  }

  void _paintLand(Canvas canvas) {
    final rings = worldRings();
    final fill = Paint()..color = VeilColors.land;
    final stroke = Paint()
      ..color = VeilColors.landStroke
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5;

    // Staggered fade-in on first paint, in the same 22-ring cadence as the
    // mockup's `animation-delay`.
    for (var i = 0; i < rings.length; i++) {
      final delay = reducedMotion ? 0.0 : (i % 22) * 22 / 800;
      final t = ((intro - delay) / (1 - delay).clamp(0.01, 1)).clamp(0.0, 1.0);
      if (t <= 0) continue;

      final path = Path();
      var f = true;
      for (final c in rings[i]) {
        final o = _p(c);
        f ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
        f = false;
      }
      path.close();

      if (t >= 1) {
        canvas.drawPath(path, fill);
        canvas.drawPath(path, stroke);
      } else {
        canvas.drawPath(path, Paint()..color = fill.color.withValues(alpha: t));
        canvas.drawPath(
          path,
          Paint()
            ..color = stroke.color.withValues(alpha: t)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.5,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_LandPainter old) =>
      old.projection != projection ||
      old.k != k ||
      old.pan != pan ||
      old.intro != intro ||
      old.soft != soft ||
      old.colours != colours;
}

class _MapPainter extends CustomPainter {
  _MapPainter({
    required this.projection,
    required this.k,
    required this.pan,
    required this.nodes,
    required this.home,
    required this.selectedId,
    required this.hoverId,
    required this.arcState,
    required this.arcProgress,
    required this.showLabels,
    required this.clockMs,
    required this.burst,
    required this.reducedMotion,
  });

  final NaturalEarth projection;
  final double k;
  final Offset pan;
  final List<MapNode> nodes;
  final LonLat? home;
  final Object? selectedId;
  final Object? hoverId;
  final ArcState arcState;
  final double arcProgress;
  final bool showLabels;
  final double clockMs;
  final double burst;
  final bool reducedMotion;

  Offset _p(LonLat c) => projection.projectPoint(c) * k + pan;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    _paintSignal(canvas);
    _paintArc(canvas);
    _paintHome(canvas);
    _paintNodes(canvas);
    if (showLabels) _paintLabels(canvas);
  }

  /// Rings searching out from the server while connecting, and one wave when
  /// it is reached.
  void _paintSignal(Canvas canvas) {
    final sel = _selectedNode;
    if (sel == null || reducedMotion) return;
    final o = _p(sel.coords);
    void ring(double t, double reach, Color colour, double width) {
      final fade = (1 - t) * (1 - t);
      canvas.drawCircle(
          o, reach * t, Paint()..color = colour.withValues(alpha: 0.10 * fade));
      canvas.drawCircle(
        o,
        reach * t,
        Paint()
          ..color = colour.withValues(alpha: 0.75 * fade)
          ..style = PaintingStyle.stroke
          ..strokeWidth = width,
      );
    }

    if (arcState == ArcState.connecting) {
      for (var i = 0; i < 3; i++) {
        ring(((clockMs + i * 800) % 2400) / 2400, 78, VeilColors.warn, 1.4);
      }
    } else if (arcState == ArcState.connected && burst < 1) {
      for (final late in const [0.0, 0.18, 0.36]) {
        final t = ((burst - late) / (1 - late)).clamp(0.0, 1.0);
        if (t > 0) {
          ring(Curves.easeOutCubic.transform(t), 210, VeilColors.accent, 2);
        }
      }
    }
  }

  void _paintArc(Canvas canvas) {
    final h = home;
    final sel = _selectedNode;
    if (h == null || sel == null || arcState == ArcState.none) return;

    final a = _p(h), b = _p(sel.coords);
    final span = (b - a).distance;
    if (span < 1) return;
    // Lifted off the surface, so a short hop still reads as a journey.
    final top = (a + b) / 2 - Offset(0, math.max(26, span * 0.28));
    final path = Path()
      ..moveTo(a.dx, a.dy)
      ..quadraticBezierTo(top.dx, top.dy, b.dx, b.dy);
    final metric = path.computeMetrics().first;
    final drawn =
        reducedMotion ? 1.0 : Curves.easeInOutCubic.transform(arcProgress);

    Paint line(Color from, Color to, double width) => Paint()
      ..shader = ui.Gradient.linear(a, b, [from, to])
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;

    if (arcState != ArcState.connected) {
      // Dashes, running towards the server while it is being reached.
      final connecting = arcState == ArcState.connecting;
      final colour = connecting ? VeilColors.warn : VeilColors.muted;
      final paint = line(colour.withValues(alpha: 0.35),
          colour.withValues(alpha: connecting ? 1 : 0.6), connecting ? 2 : 1.3);
      const dash = 6.0, step = 13.0;
      final shift =
          connecting && !reducedMotion ? clockMs / 1000 * 52 % step : 0.0;
      for (var d = shift - step; d < metric.length * drawn; d += step) {
        final to = math.min(d + dash, metric.length * drawn);
        if (to > 0) {
          canvas.drawPath(metric.extractPath(math.max(0, d), to), paint);
        }
      }
      if (connecting && !reducedMotion) {
        _comet(canvas, metric, (clockMs % 1200) / 1200, VeilColors.warn);
      }
      return;
    }

    final visible = metric.extractPath(0, metric.length * drawn);
    canvas.drawPath(
      visible,
      line(VeilColors.info.withValues(alpha: 0.12),
          VeilColors.accent.withValues(alpha: 0.35), 7)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawPath(visible, line(VeilColors.info, VeilColors.accentHi, 2));

    // Traffic: out and back, never in step with each other.
    if (reducedMotion || drawn < 1) return;
    _comet(canvas, metric, (clockMs % 2400) / 2400, VeilColors.accentHi);
    _comet(canvas, metric, ((clockMs + 1200) % 2400) / 2400,
        VeilColors.accentHi);
    _comet(canvas, metric, 1 - ((clockMs + 700) % 3000) / 3000,
        VeilColors.info, back: true);
  }

  void _comet(Canvas canvas, ui.PathMetric metric, double t, Color colour,
      {bool back = false}) {
    // Fades at both ends, so nothing pops up or vanishes.
    final alpha = (math.min(t, 1 - t) * 8).clamp(0.0, 1.0);
    final at = metric.length * t;
    for (var i = 7; i >= 0; i--) {
      final d = back ? at + i * 3.2 : at - i * 3.2;
      final p = metric.getTangentForOffset(d.clamp(0.0, metric.length));
      if (p == null) continue;
      canvas.drawCircle(
        p.position,
        2.8 * (1 - i / 9),
        Paint()..color = colour.withValues(alpha: alpha * (1 - i / 8)),
      );
    }
    final head = metric.getTangentForOffset(at);
    if (head == null) return;
    canvas.drawCircle(
      head.position,
      6,
      Paint()
        ..color = colour.withValues(alpha: 0.4 * alpha)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
  }

  MapNode? get _selectedNode {
    for (final n in nodes) {
      if (n.id == selectedId) return n;
    }
    return null;
  }

  void _paintHome(Canvas canvas) {
    final h = home;
    if (h == null) return;
    final o = _p(h);

    if (!reducedMotion) {
      final t = (clockMs % 3400) / 3400;
      final r = 5 * (0.5 + 2.9 * Curves.easeOut.transform(t));
      final a = (0.65 * (1 - t / 0.7)).clamp(0.0, 1.0);
      if (a > 0) {
        canvas.drawCircle(
          o,
          r,
          Paint()
            ..color = VeilColors.info.withValues(alpha: a)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1,
        );
      }
    }
    canvas.drawCircle(o, 3.4, Paint()..color = VeilColors.info);
    canvas.drawCircle(
      o,
      3.4,
      Paint()
        ..color = VeilColors.bg
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    if (showLabels) {
      _text(canvas, 'YOU', o.translate(0, -13), VeilColors.info, 9.5);
    }
  }

  void _paintNodes(Canvas canvas) {
    for (var i = 0; i < nodes.length; i++) {
      final n = nodes[i];
      final o = _p(n.coords);
      final selected = n.id == selectedId;
      final hovered = n.id == hoverId;
      final alpha = n.dimmed ? 0.25 : 1.0;

      final colour = n.offline
          ? VeilColors.muted
          : n.busy
              ? VeilColors.warn
              : VeilColors.accentHi;
      final haloColour = n.offline
          ? VeilColors.muted
          : n.busy
              ? VeilColors.warn
              : VeilColors.accent;

      // Ping ring — phase-offset per node so they never pulse in unison.
      if (!reducedMotion && !selected && !n.offline && !n.dimmed) {
        final t = ((clockMs + i * 370) % 3000) / 3000;
        final r = 4 * (0.5 + 2.9 * Curves.easeOut.transform(t));
        final a = (0.65 * (1 - t / 0.7)).clamp(0.0, 1.0);
        if (a > 0) {
          canvas.drawCircle(
            o,
            r,
            Paint()
              ..color = haloColour.withValues(alpha: a * alpha)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.1,
          );
        }
      }

      canvas.drawCircle(
        o,
        selected ? 12 : (hovered ? 9 : 7),
        Paint()
          ..color = haloColour
              .withValues(alpha: (selected ? 0.28 : (hovered ? 0.3 : 0.14)) * alpha),
      );

      if (selected) _paintSelectionRing(canvas, o, haloColour);

      canvas.drawCircle(
        o,
        selected ? 5 : 3.2,
        Paint()..color = colour.withValues(alpha: alpha),
      );
      canvas.drawCircle(
        o,
        selected ? 5 : 3.2,
        Paint()
          ..color = VeilColors.bg.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }
  }

  /// Dashed ring, rotating once every 9 s.
  void _paintSelectionRing(Canvas canvas, Offset centre, Color colour) {
    const r = 16.0;
    final rot = reducedMotion ? 0.0 : (clockMs % 9000) / 9000 * 2 * math.pi;
    final paint = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    // 3-on / 5-off dashes, drawn as arcs.
    const dash = 3.0, gap = 5.0;
    final circumference = 2 * math.pi * r;
    final step = (dash + gap) / circumference * 2 * math.pi;
    final sweep = dash / circumference * 2 * math.pi;
    for (var a = 0.0; a < 2 * math.pi; a += step) {
      canvas.drawArc(
        Rect.fromCircle(center: centre, radius: r),
        a + rot,
        sweep,
        false,
        paint,
      );
    }
  }

  /// One name per spot. Servers in one city sit on top of each other, and
  /// their names did too.
  void _paintLabels(Canvas canvas) {
    final left = [
      for (final n in nodes)
        if (!n.dimmed && n.label.isNotEmpty) (node: n, at: _p(n.coords)),
    ]..sort((a, b) => _rank(b.node) - _rank(a.node));
    final taken = <Rect>[
      if (home != null)
        Rect.fromCenter(
            center: _p(home!).translate(0, -18), width: 30, height: 14),
    ];
    while (left.isNotEmpty) {
      final first = left.removeAt(0);
      var more = 0;
      left.removeWhere((o) {
        final same = (o.at - first.at).distance < 44;
        if (same) more++;
        return same;
      });
      final n = first.node;
      final selected = n.id == selectedId;
      final name = n.label.length > 24
          ? '${n.label.substring(0, 23).trimRight()}…'
          : n.label;
      final box = _text(
        canvas,
        more == 0 ? name.toUpperCase() : '${name.toUpperCase()}  +$more',
        first.at.translate(0, selected ? -20 : -15),
        selected ? VeilColors.accentHi : VeilColors.text2,
        9.5,
        unless: selected ? const [] : taken,
      );
      if (box != null) taken.add(box);
    }
  }

  int _rank(MapNode n) => n.id == selectedId
      ? 2
      : n.id == hoverId
          ? 1
          : 0;

  /// Outlined text, so labels stay readable over land and sea alike — the
  /// mockup gets this from SVG `paint-order: stroke`.
  ///
  /// Returns the space it took, or null when that would cover one of [unless].
  Rect? _text(Canvas canvas, String s, Offset at, Color colour, double size,
      {List<Rect> unless = const []}) {
    TextPainter builder(TextStyle style) => TextPainter(
          text: TextSpan(text: s, style: style),
          textDirection: TextDirection.ltr,
        )..layout();

    final outline = builder(VeilText.mono(size: size, weight: 600).copyWith(
      foreground: Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round
        ..color = VeilColors.bg,
    ));
    final fill = builder(VeilText.mono(size: size, weight: 600, color: colour));

    final origin = Offset(at.dx - fill.width / 2, at.dy - fill.height);
    final box = (origin & fill.size).inflate(3);
    if (unless.any(box.overlaps)) return null;
    outline.paint(canvas, origin);
    fill.paint(canvas, origin);
    return box;
  }

  @override
  bool shouldRepaint(_MapPainter old) => true;
}

// ── Chrome ───────────────────────────────────────────────────────────────────

/// The card that names a server under the pointer.
class MapTooltip extends StatelessWidget {
  const MapTooltip({super.key, required this.node, required this.at});

  final MapNode node;
  final Offset at;

  @override
  Widget build(BuildContext context) {
    final title = node.name.isEmpty ? node.label : node.name;
    final meta = <String>[
      if (node.label.isNotEmpty && node.label != title) node.label,
      if (node.ping != null && node.ping! >= 0) '${node.ping} ms',
      if (node.load > 0) '${node.load}% load',
      if (node.subtitle.isNotEmpty) node.subtitle,
    ].join('  ·  ');

    return Positioned(
      left: at.dx,
      top: at.dy,
      child: FractionalTranslation(
        translation: const Offset(-0.5, -1.2),
        child: IgnorePointer(
          child: Container(
            padding: const EdgeInsets.fromLTRB(11, 8, 11, 8),
            decoration: BoxDecoration(
              color: VeilColors.elev,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: VeilColors.border),
              boxShadow: [
                BoxShadow(color: VeilColors.shadow(0.55), blurRadius: 34, offset: Offset(0, 14)),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  node.cc.isEmpty ? title : '$title · ${node.cc}',
                  style: VeilText.ui(size: 12.5, weight: 600),
                ),
                if (meta.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(meta,
                        style: VeilText.mono(size: 10.5, color: VeilColors.muted)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ZoomStack extends StatelessWidget {
  const _ZoomStack({
    required this.onIn,
    required this.onOut,
    required this.onReset,
    required this.canIn,
    required this.canOut,
  });

  final VoidCallback onIn;
  final VoidCallback onOut;
  final VoidCallback onReset;
  final bool canIn;
  final bool canOut;

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData icon, String tip, VoidCallback? tap, {bool divider = false}) =>
        Container(
          decoration: divider
              ? BoxDecoration(
                  border: Border(top: BorderSide(color: VeilColors.borderSoft)))
              : null,
          child: Tooltip(
            message: tip,
            child: InkWell(
              onTap: tap,
              child: SizedBox(
                width: 32,
                height: 31,
                child: Icon(icon,
                    size: 14,
                    color: tap == null ? VeilColors.muted : VeilColors.text2),
              ),
            ),
          ),
        );

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        decoration: BoxDecoration(
          color: VeilColors.surface.withValues(alpha: 0.82),
          border: Border.all(color: VeilColors.border),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            btn(Icons.add_rounded, 'Zoom in', canIn ? onIn : null),
            btn(Icons.remove_rounded, 'Zoom out', canOut ? onOut : null,
                divider: true),
            btn(Icons.refresh_rounded, 'Fit world', canOut ? onReset : null,
                divider: true),
          ],
        ),
      ),
    );
  }
}
