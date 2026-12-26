import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, Ticker;

import '../../services/geo/world_atlas.dart' show LonLat;
import '../../theme.dart';
import '../map/map_canvas.dart' show ArcState, MapNode, MapTooltip;
import 'earth_camera.dart';
import 'earth_pictures.dart';

/// The Earth from space, with the route drawn over it.
///
/// Idle it is the whole globe at night. Connecting drops the camera to low
/// orbit over the route, and the sun comes up over the horizon once the
/// tunnel is there.
///
/// The globe itself is expensive and barely moves, so it is drawn into a
/// picture that is only refreshed when something in it has shifted. The route
/// and the pins are drawn over that on every frame.
class EarthView extends StatefulWidget {
  const EarthView({
    super.key,
    required this.nodes,
    this.home,
    this.selectedId,
    this.onSelect,
    this.arc = ArcState.none,
    this.inset = EdgeInsets.zero,
    this.top = 0,
    this.bottom = 0,
    this.interactive = true,
  });

  final List<MapNode> nodes;
  final LonLat? home;
  final Object? selectedId;
  final ValueChanged<Object>? onSelect;
  final ArcState arc;

  /// Space at the edges that something else covers. The Earth still shows
  /// through there, but is composed for what is left.
  final EdgeInsets inset;

  /// Height of the bar across the top of what is left.
  final double top;

  /// Height the panels along the bottom cover.
  final double bottom;

  /// Turned by dragging and zoomed by the wheel.
  final bool interactive;

  @override
  State<EarthView> createState() => _EarthViewState();
}

class _EarthViewState extends State<EarthView>
    with SingleTickerProviderStateMixin {
  final _pictures = EarthPictures.I;
  late final Ticker _ticker;
  late final AppLifecycleListener _life;
  final _frame = ValueNotifier(0);
  ui.FragmentShader? _shader;
  ui.Image? _blank;

  // The state of the scene. Everything runs 0..1 unless said otherwise.
  double _t = 0; // seconds
  double _z = 0; // orbit: 0 the whole globe, 1 the route
  double _go = 0; // how much of the route is drawn
  double _on = 0; // sunrise
  double _tex = 0; // the pictures fading in
  double _near = 0; // the close-up fading in
  double _hit = 9; // seconds since the server was reached
  EarthCamera? _cam;

  double _zoom = 1, _zoomTo = 1;
  Offset _turned = Offset.zero;
  bool _dragging = false;

  Duration _last = Duration.zero;
  double _unfocused = 0;
  bool _focused = true, _shown = true;

  Size _size = Size.zero;
  double _dpr = 1;
  bool _exact = true;
  Object? _hoverId;

  /// Pixels to a logical pixel the globe is drawn with.
  double get _res => _dpr * _quality;

  // The globe as last drawn, and what it was drawn from.
  ui.Image? _shot;
  EarthCamera? _shotCam;
  List<double> _shotOf = const [];
  Size _shotSize = Size.zero;
  double _shotRes = 1;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _life = AppLifecycleListener(onStateChange: _lifecycle);
    _pictures.addListener(_picturesChanged);
    _pictures.hold();
    if (widget.arc == ArcState.connected) _z = _go = _on = 1;
    _makeShader();
    SchedulerBinding.instance.addTimingsCallback(_timed);
    _ticker.start();
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_timed);
    if (_shot != null) _pictures.proven();
    _ticker.dispose();
    _life.dispose();
    _pictures.removeListener(_picturesChanged);
    if (_shown) _pictures.release();
    _shader?.dispose();
    _shot?.dispose();
    _blank?.dispose();
    _frame.dispose();
    super.dispose();
  }

  // Whether this machine keeps up. Two steps down in sharpness, then the flat
  // map: a smooth simple page beats a beautiful one that stutters.
  double _quality = 1;
  int _seen = 0, _spent = 0;

  void _timed(List<ui.FrameTiming> frames) {
    if (!_pictures.ready || !_focused || _tex < 1) return;
    for (final f in frames) {
      _spent += f.rasterDuration.inMilliseconds;
      if (++_seen < 60) continue;
      final each = _spent / _seen;
      _seen = _spent = 0;
      _pictures.proven();
      if (each < 40) continue;
      if (_quality < 0.55) {
        _pictures.giveUp('$each ms a frame');
      } else {
        _quality *= 0.7;
        _shotOf = const [];
      }
      return;
    }
  }

  void _makeShader() => _shader ??= _pictures.shader();

  void _picturesChanged() {
    if (!mounted) return;
    _makeShader();
    _shotOf = const [];
    _wake();
  }

  void _lifecycle(AppLifecycleState s) {
    _focused = s == AppLifecycleState.resumed;
    final shown =
        s == AppLifecycleState.resumed || s == AppLifecycleState.inactive;
    if (shown != _shown) {
      _shown = shown;
      if (!shown && _shot != null) _pictures.proven();
      // Minimised or in the tray: give the memory back.
      shown ? _pictures.hold() : _pictures.release();
    }
    shown ? _wake() : _ticker.stop();
  }

  bool get _still => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  void _wake() {
    _unfocused = 0;
    if (!_shown || _ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  @override
  void didUpdateWidget(EarthView old) {
    super.didUpdateWidget(old);
    if (old.arc != widget.arc || old.selectedId != widget.selectedId) {
      // Whatever the user had turned it to was about the old route.
      _turned = Offset.zero;
      _zoomTo = 1;
    }
    _wake();
  }

  MapNode? get _place {
    for (final n in widget.nodes) {
      if (n.id == widget.selectedId) return n;
    }
    return null;
  }

  bool get _going =>
      widget.arc == ArcState.connecting || widget.arc == ArcState.connected;

  // ── Time ───────────────────────────────────────────────────────────────────

  void _tick(Duration now) {
    final dt = _last == Duration.zero
        ? 0.016
        : ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.2);
    _last = now;
    if (_size.isEmpty) return;
    final still = _still;
    if (!still) _t += dt;

    double to(double v, double goal, double seconds) => still
        ? goal
        : v < goal
            ? math.min(goal, v + dt / seconds)
            : math.max(goal, v - dt / seconds);
    double ease(double speed) => still ? 1 : 1 - math.exp(-dt * speed);

    final up = widget.arc == ArcState.connected;
    final was = _go;
    // Drawn at the pace of a handshake, and hurried along when that is over
    // before the line is.
    _go = to(_go, _going ? 1 : 0, !_going ? 0.5 : (up ? 0.9 : 2.1));
    if (up && was < 1 && _go >= 1 && !still) _hit = 0;
    if (up && _go >= 1 && _on == 0 && _hit > 8 && !still) _hit = 0;
    _on = to(_on, up && _go > 0.75 ? 1 : 0, up ? 1.6 : 0.8);
    _hit = math.min(9, _hit + dt);
    _z += ((_going ? 1 : 0) - _z) * ease(1.9);
    if ((_z - (_going ? 1 : 0)).abs() < 0.0005) _z = _going ? 1 : 0;
    _zoom += (_zoomTo - _zoom) * ease(9);
    if (_pictures.ready) _tex = to(_tex, 1, 0.9);

    final aim = _aim();
    final had = _cam;
    if (had == null || still) {
      _cam = aim;
    } else {
      final f = _dragging ? 1.0 : ease(2.6);
      _cam = EarthCamera(
        // Follows a resize at once; only the camera has inertia.
        centre: aim.centre,
        radius: aim.radius,
        lon: had.lon + turn(had.lon, aim.lon) * f,
        lat: had.lat + (aim.lat - had.lat) * f,
      );
    }
    _closeUp(aim);
    final near = _useNear && _pictures.near != null;
    _near = near ? to(_near, 1, 0.5) : 0;

    _frame.value++;

    final settled = _tex >= 1 &&
        (_go == 0 || _go == 1) &&
        (_on == 0 || _on == 1) &&
        _hit > 2.5 &&
        (_near == 0 || _near == 1);
    if (still && settled) return _ticker.stop();
    // Someone else's window is in front, quite possibly a game that wants the
    // graphics card to itself.
    if (_focused || !settled) {
      _unfocused = 0;
    } else if ((_unfocused += dt) > 3) {
      _ticker.stop();
    }
  }

  Rect get _area => widget.inset.deflateRect(Offset.zero & _size);

  EarthCamera _aim() {
    final sway = _still ? 0.0 : math.sin(_t * 0.09);
    final z = Curves.easeInOutCubic.transform(_z.clamp(0.0, 1.0));
    return EarthCamera.aim(
      area: _area,
      top: widget.top,
      bottom: widget.bottom,
      z: z,
      home: widget.home,
      place: _place?.coords,
      sway: sway,
    ).moved(zoom: _zoom, about: _area.center, turned: _turned);
  }

  /// The whole-world picture has about 650 pixels to a globe radius.
  bool get _useNear =>
      EarthPictures.hasDetail && (_cam?.radius ?? 0) * _dpr > 690;

  void _closeUp(EarthCamera aim) {
    if (!_pictures.ready) return;
    if (!_useNear) return _pictures.doneNear();
    final lat = (aim.lat + 40 * _z).clamp(-45.0, 45.0);
    _pictures.wantNear(Offset((aim.lon / 360 + 0.5) % 1, 0.5 - lat / 180));
  }

  // ── The globe ──────────────────────────────────────────────────────────────

  ui.Image get _none {
    final had = _blank;
    if (had != null) return had;
    final rec = ui.PictureRecorder();
    ui.Canvas(rec).drawColor(const Color(0xFF000000), BlendMode.src);
    final pic = rec.endRecording();
    final img = pic.toImageSync(1, 1);
    pic.dispose();
    return _blank = img;
  }

  /// The globe, redrawn only if it would look different.
  ui.Image? _globe() {
    final cam = _cam, s = _shader;
    if (cam == null || s == null || _size.isEmpty) return null;
    final on = Curves.easeInOutCubic.transform(_on);
    final drift = (_t * 0.00022) % 1;
    final of = [on, _tex, _near];
    final from = _shotCam;
    final same = _shot != null &&
        from != null &&
        _shotSize == _size &&
        _shotRes == _res &&
        listEquals(of, _shotOf) &&
        cam.shift(from) * _dpr < 0.3;
    if (same) return _shot;

    // Halved, the world fits the small globe pixel for pixel; the full size
    // would skip texels and glitter as it turned.
    final small = cam.radius * _dpr < 340;
    final day = small ? _pictures.daySmall : _pictures.day;
    final sky = small ? _pictures.skySmall : _pictures.sky;
    final near = _near > 0 ? _pictures.near : null;
    // The picture is let go before the view is when the window is hidden.
    final loaded = day != null && sky != null;
    if (!loaded && _shot != null && _tex > 0) return _shot;

    double mix(double a, double b) => a + (b - a) * on;
    final w = (_size.width * _res).ceil(), h = (_size.height * _res).ceil();
    var i = 0;
    for (final v in [
      cam.centre.dx, cam.centre.dy,
      _size.width, _size.height,
      cam.radius,
      1 / (cam.radius * _res),
      (_t * 7) % 50,
      drift,
      on,
      cam.lon * math.pi / 180,
      cam.lat * math.pi / 180,
      loaded ? _tex : 0.0,
      mix(-0.80, 0.46), mix(0.46, 0.62), mix(-0.62, -0.84),
      near?.left ?? 0, near?.top ?? 0, near?.width ?? 1, near?.height ?? 1,
      near == null ? 0.0 : _near,
    ]) {
      s.setFloat(i++, v);
    }
    // Not medium: that picks a blurred copy along the date line, where the map
    // jumps from one edge to the other, and leaves a row of dots there.
    const fine = FilterQuality.low;
    s.setImageSampler(0, day ?? _none, filterQuality: fine);
    s.setImageSampler(1, sky ?? _none, filterQuality: fine);
    s.setImageSampler(2, (near == null ? null : _pictures.dayNear) ?? _none,
        filterQuality: fine);
    s.setImageSampler(3, (near == null ? null : _pictures.skyNear) ?? _none,
        filterQuality: fine);

    try {
      final rec = ui.PictureRecorder();
      ui.Canvas(rec)
        ..scale(_res)
        ..drawRect(Offset.zero & _size, Paint()..shader = s);
      final pic = rec.endRecording();
      final shot = pic.toImageSync(w, h);
      pic.dispose();
      _shot?.dispose();
      _shot = shot;
    } catch (e) {
      _pictures.giveUp(e);
      return null;
    }
    _shotCam = cam;
    _shotOf = of;
    _shotSize = _size;
    _shotRes = _res;
    return _shot;
  }

  // ── Touch ──────────────────────────────────────────────────────────────────

  MapNode? _nodeAt(Offset at) {
    final cam = _cam;
    if (cam == null) return null;
    MapNode? best;
    var reach = 18.0;
    for (final n in widget.nodes) {
      if (n.dimmed) continue;
      final p = cam.project(onGlobe(n.coords));
      if (p.$2 < 0.08) continue;
      final d = (p.$1 - at).distance;
      if (d < reach) {
        reach = d;
        best = n;
      }
    }
    return best;
  }

  void _tap(Offset at) {
    final n = _nodeAt(at);
    if (n != null && n.id != widget.selectedId) widget.onSelect?.call(n.id);
  }

  double _zoomFrom = 1;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        _size = box.biggest;
        // Past this there is nothing more to see, only more to draw.
        final dpr = MediaQuery.devicePixelRatioOf(context);
        _dpr = math.min(2.5, dpr);
        _exact = _dpr == dpr;

        Widget scene = RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: _ScenePainter(this, repaint: _frame),
          ),
        );
        scene = GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _tap(d.localPosition),
          onScaleStart: !widget.interactive
              ? null
              : (_) {
                  _dragging = true;
                  _zoomFrom = _zoom;
                  _wake();
                },
          onScaleUpdate: !widget.interactive
              ? null
              : (d) {
                  final cam = _cam;
                  if (cam == null) return;
                  final deg = 180 / math.pi / cam.radius;
                  final level = math.max(
                      0.35, math.cos(cam.lat * math.pi / 180).abs());
                  _turned = Offset(
                    _turned.dx - d.focalPointDelta.dx * deg / level,
                    (_turned.dy + d.focalPointDelta.dy * deg)
                        .clamp(-70.0, 70.0),
                  );
                  if (d.scale != 1) {
                    _zoom = _zoomTo = (_zoomFrom * d.scale).clamp(0.8, 2.2);
                  }
                  _wake();
                },
          onScaleEnd: !widget.interactive ? null : (_) => _dragging = false,
          child: scene,
        );
        if (widget.interactive) {
          scene = Listener(
            onPointerSignal: (e) {
              if (e is! PointerScrollEvent) return;
              _zoomTo = (_zoomTo * (e.scrollDelta.dy < 0 ? 1.14 : 1 / 1.14))
                  .clamp(0.8, 2.2);
              _wake();
            },
            child: scene,
          );
        }

        final hovered = _hoverId == null
            ? null
            : widget.nodes.where((n) => n.id == _hoverId).firstOrNull;
        return ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              MouseRegion(
                cursor: _hoverId != null
                    ? SystemMouseCursors.click
                    : widget.interactive
                        ? SystemMouseCursors.grab
                        : MouseCursor.defer,
                onHover: (e) {
                  final id = _nodeAt(e.localPosition)?.id;
                  if (id != _hoverId) setState(() => _hoverId = id);
                },
                onExit: (_) {
                  if (_hoverId != null) setState(() => _hoverId = null);
                },
                child: Semantics(
                  label: _place == null
                      ? 'Earth'
                      : 'Earth, with the way to ${_place!.label}',
                  child: scene,
                ),
              ),
              if (hovered != null && _cam != null)
                MapTooltip(
                  node: hovered,
                  at: _cam!.project(onGlobe(hovered.coords)).$1,
                ),
            ],
          ),
        );
      });
}

// ── What is drawn over the globe ─────────────────────────────────────────────

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.s, {super.repaint});

  final _EarthViewState s;

  static const _space = Color(0xFF030608);
  static const _aqua = Color(0xFF5AE8C8);
  static const _pale = Color(0xFFA8FFF0);
  static const _blue = Color(0xFF4BAEED);
  static const _amber = Color(0xFFF2A618);
  static const _grey = Color(0xFF9AA0AC);

  // Laying text out is the slowest thing here and the words rarely change.
  static final _words = <(String, Color, double), TextPainter>{};

  @override
  bool shouldRepaint(_ScenePainter old) => true;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.clipRect(box);
    final globe = s._globe();
    if (globe == null) {
      canvas.drawRect(box, Paint()..color = _space);
    } else {
      canvas.drawImageRect(
        globe,
        Rect.fromLTWH(
            0, 0, globe.width.toDouble(), globe.height.toDouble()),
        Rect.fromLTWH(0, 0, globe.width / s._shotRes, globe.height / s._shotRes),
        // One to one, so nothing is softened on the way to the screen.
        Paint()
          ..filterQuality =
              s._exact && s._quality == 1 ? FilterQuality.none : FilterQuality.medium,
      );
    }
    final cam = s._cam;
    if (cam == null || !s._pictures.ready && s._tex == 0) return;

    final home = s.widget.home, place = s._place;
    final still = s._still;
    final alpha = s._tex;
    final route =
        home == null || place == null ? null : EarthRoute(home, place.coords);
    final apart = route != null && !route.tooShort;

    _others(canvas, cam, alpha, still);
    if (apart) _way(canvas, cam, route, alpha, still);
    if (place != null) _signal(canvas, cam, place, alpha, still);

    final taken = <Rect>[];
    if (home != null && (apart || place == null)) {
      final p = cam.project(onGlobe(home));
      if (p.$2 > 0) {
        final fade = alpha * (p.$2 * 8).clamp(0.0, 1.0);
        _ground(canvas, cam, home, 11 / cam.radius, 1.6,
            _blue.withValues(alpha: 0.8 * fade));
        canvas.drawCircle(p.$1, 5, Paint()..color = _blue.withValues(alpha: fade));
        canvas.drawCircle(
            p.$1, 2, Paint()..color = Colors.white.withValues(alpha: fade));
        // Keeps out of the way of the server's own name when both are close.
        final to = place == null ? null : cam.project(onGlobe(place.coords)).$1;
        final below = to != null && to.dy < p.$1.dy;
        if (fade > 0.4) {
          taken.add(_name(canvas, 'YOU', p.$1.translate(0, below ? 25 : -25),
              const Color(0xFF8FD0FA)));
        }
      }
    }
    if (place != null) {
      final p = cam.project(onGlobe(place.coords));
      if (p.$2 > 0) {
        final fade = alpha * (p.$2 * 8).clamp(0.0, 1.0);
        final colour = place.offline
            ? _grey
            : s.widget.arc == ArcState.connecting
                ? _amber
                : _aqua;
        canvas.drawCircle(
          p.$1,
          15,
          Paint()
            ..shader = ui.Gradient.radial(p.$1, 15, [
              colour.withValues(alpha: 0.75 * fade),
              colour.withValues(alpha: 0),
            ], const [0.35, 1]),
        );
        canvas.drawCircle(p.$1, 7, Paint()..color = colour.withValues(alpha: fade));
        canvas.drawCircle(
            p.$1, 2.8, Paint()..color = Colors.white.withValues(alpha: fade));
        if (fade > 0.4 && place.label.isNotEmpty) {
          final from = home == null ? null : cam.project(onGlobe(home)).$1;
          final above = apart && from != null && from.dy > p.$1.dy + 4;
          taken.add(_name(
              canvas, place.label, p.$1.translate(0, above ? -28 : 28), _pale));
        }
      }
    }
    _names(canvas, cam, alpha, taken);
  }

  /// Every other server, as a small light.
  void _others(Canvas canvas, EarthCamera cam, double alpha, bool still) {
    for (var i = 0; i < s.widget.nodes.length; i++) {
      final n = s.widget.nodes[i];
      if (n.id == s.widget.selectedId) continue;
      final p = cam.project(onGlobe(n.coords));
      if (p.$2 < 0.05) continue;
      final hover = n.id == s._hoverId;
      final fade =
          alpha * (n.dimmed ? 0.25 : 1) * ((p.$2 - 0.05) * 8).clamp(0.0, 1.0);
      final colour = n.offline
          ? _grey
          : n.busy
              ? _amber
              : _aqua;
      final beat = still ? 0.4 : (s._t / 3 + i * 0.37) % 1;
      _ground(canvas, cam, n.coords, (7 + beat * 9) / cam.radius, 1.4,
          colour.withValues(alpha: (1 - beat) * 0.7 * fade));
      canvas.drawCircle(p.$1, hover ? 5 : 3.5,
          Paint()..color = colour.withValues(alpha: fade));
    }
  }

  void _names(Canvas canvas, EarthCamera cam, double alpha, List<Rect> taken) {
    if (alpha < 0.6) return;
    for (final n in s.widget.nodes) {
      if (n.id == s.widget.selectedId || n.dimmed || n.label.isEmpty) continue;
      final p = cam.project(onGlobe(n.coords));
      if (p.$2 < 0.2) continue;
      final word = _word(n.label, const Color(0xFFD5DAE2), 10);
      final at = p.$1.translate(0, -18);
      final box = Rect.fromCenter(
          center: at, width: word.width + 12, height: word.height + 5);
      if (taken.any(box.overlaps)) continue;
      taken.add(box.inflate(3));
      _plate(canvas, box, 0.5);
      word.paint(canvas, box.topLeft + const Offset(6, 2.5));
    }
  }

  void _way(Canvas canvas, EarthCamera cam, EarthRoute route, double alpha,
      bool still) {
    final go = Curves.easeInOutCubic.transform(s._go);
    final a = cam.project(route.at(0)).$1, b = cam.project(route.at(1)).$1;

    // Before connecting, only a hint of where it would go.
    if (go < 1 && s.widget.arc == ArcState.selected) {
      final dots = <Offset>[
        for (var i = 1; i < 36; i++)
          if (cam.project(route.at(i / 36)) case final p when cam.sees(p)) p.$1,
      ];
      canvas.drawPoints(
        ui.PointMode.points,
        dots,
        Paint()
          ..color = _pale.withValues(alpha: 0.55 * alpha * (1 - go))
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
    }
    if (go <= 0.001) return;

    final path = Path();
    var pen = false;
    late (Offset, double) tip;
    for (var i = 0; i <= 90; i++) {
      tip = cam.project(route.at(go * i / 90));
      if (!cam.sees(tip)) {
        pen = false;
        continue;
      }
      pen
          ? path.lineTo(tip.$1.dx, tip.$1.dy)
          : path.moveTo(tip.$1.dx, tip.$1.dy);
      pen = true;
    }
    for (final (width, strength, dark) in const [
      (9.0, 0.38, true),
      (14.0, 0.16, false),
      (7.0, 0.34, false),
      (3.2, 1.0, false),
    ]) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = width;
      final v = strength * alpha;
      if (dark) {
        paint.color = const Color(0xFF03110F).withValues(alpha: v);
      } else {
        paint.shader = ui.Gradient.linear(
            a,
            (b - a).distance < 1 ? a.translate(1, 0) : b,
            [_blue.withValues(alpha: v), _aqua.withValues(alpha: v)]);
      }
      canvas.drawPath(path, paint);
    }

    if (go < 1) {
      _spark(canvas, tip.$1, 5, _aqua, alpha);
    } else if (s._on > 0 && !still) {
      for (var m = 0; m < 4; m++) {
        final q = (s._t * 0.36 + m / 4) % 1;
        final back = m == 3;
        final ends = math.min(1.0, math.min(q, 1 - q) * 9);
        for (var i = 14; i >= 0; i--) {
          final u = ((back ? 1 - q : q) + (back ? i : -i) * 0.008)
              .clamp(0.0, 1.0);
          final p = cam.project(route.at(u));
          if (!cam.sees(p)) continue;
          canvas.drawCircle(
            p.$1,
            3.4 * (1 - i / 19),
            Paint()
              ..color = (i == 0 ? Colors.white : (back ? _blue : _pale))
                  .withValues(alpha: (1 - i / 15) * ends * s._on * alpha),
          );
        }
      }
    }
  }

  /// Rings on the ground around the server: searching, reached, holding.
  void _signal(Canvas canvas, EarthCamera cam, MapNode place, double alpha,
      bool still) {
    if (s.widget.arc == ArcState.connecting) {
      for (var i = 0; i < 3; i++) {
        final q = still ? 0.4 : (s._t * 0.6 + i / 3) % 1;
        _ground(canvas, cam, place.coords, (8 + q * 70) / cam.radius, 2,
            _amber.withValues(alpha: (1 - q) * alpha));
      }
    }
    if (s._hit < 2.6) {
      for (var i = 0; i < 3; i++) {
        final q = (s._hit - i * 0.22) / 1.9;
        if (q > 0 && q < 1) {
          _ground(canvas, cam, place.coords, q * 0.85, 2.5 * (1 - q) + 0.5,
              _pale.withValues(alpha: (1 - q) * 0.9 * alpha));
        }
      }
    }
    final idle = s.widget.arc == ArcState.selected;
    if (s._on > 0 || idle) {
      final q = still ? 0.4 : (s._t * 0.4) % 1;
      _ground(canvas, cam, place.coords, (10 + q * 34) / cam.radius, 1.8,
          _aqua.withValues(alpha: (1 - q) * alpha * (idle ? 0.7 : s._on)));
    }
  }

  void _ground(Canvas canvas, EarthCamera cam, LonLat at, double reach,
      double width, Color colour) {
    final path = Path();
    var pen = false;
    for (final v in ringAround(at, reach)) {
      final p = cam.project(v);
      if (p.$2 < 0) {
        pen = false;
        continue;
      }
      pen ? path.lineTo(p.$1.dx, p.$1.dy) : path.moveTo(p.$1.dx, p.$1.dy);
      pen = true;
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = colour,
    );
  }

  void _spark(Canvas canvas, Offset at, double r, Color colour, double alpha) {
    canvas.drawCircle(
      at,
      r * 3.6,
      Paint()
        ..shader = ui.Gradient.radial(at, r * 3.6, [
          colour.withValues(alpha: 0.8 * alpha),
          colour.withValues(alpha: 0),
        ]),
    );
    canvas.drawCircle(at, r, Paint()..color = Colors.white.withValues(alpha: alpha));
  }

  static TextPainter _word(String text, Color colour, double size) {
    if (_words.length > 200) _words.clear();
    final short =
        text.length > 24 ? '${text.substring(0, 23).trimRight()}…' : text;
    return _words[(short, colour, size)] ??= TextPainter(
      text: TextSpan(
          text: short.toUpperCase(),
          style: VeilText.mono(size: size, weight: 700, color: colour)),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  static void _plate(Canvas canvas, Rect box, double alpha) => canvas.drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(6)),
        Paint()..color = const Color(0xFF07090C).withValues(alpha: alpha),
      );

  static Rect _name(Canvas canvas, String text, Offset at, Color colour) {
    final word = _word(text, colour, 11.5);
    final box = Rect.fromCenter(
        center: at, width: word.width + 14, height: word.height + 6);
    _plate(canvas, box, 0.74);
    word.paint(canvas, box.topLeft + const Offset(7, 3));
    return box.inflate(3);
  }
}
