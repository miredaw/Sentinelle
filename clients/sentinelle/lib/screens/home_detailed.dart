import 'dart:io' show Platform;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/storage.dart';
import '../services/vpn/leak_guard.dart';
import '../services/vpn/vpn_engine.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/connection_details.dart';
import '../widgets/earth/earth_view.dart';
import '../widgets/error_panel.dart';
import '../widgets/map/map_canvas.dart';
import '../widgets/map/server_nodes.dart';
import '../widgets/update_banner.dart';
import 'locations_screen.dart' show pingColour;

ArcState _arcOf(AppState state, ServerConfig? server) => server == null
    ? ArcState.none
    : state.isConnected
        ? ArcState.connected
        : state.isBusyConnecting
            ? ArcState.connecting
            : ArcState.selected;

Future<void> _pick(AppState state, Object id) async {
  for (final s in state.servers) {
    if (s.id == id) return state.selectServer(s);
  }
}

/// The Earth with this account's servers on it.
///
/// On a computer the shell lays it across the whole window, behind the
/// [sidebar] and the page; on a phone it takes the map's place.
class HomeEarth extends StatelessWidget {
  const HomeEarth({super.key, required this.state, this.sidebar});

  final AppState state;

  /// Width of the menu over its left edge. Null on a phone.
  final double? sidebar;

  /// On a phone, the part of [page] its cards leave free. Known only once they
  /// have been laid out.
  static final gap = ValueNotifier<Rect?>(null);
  static final page = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final server = state.activeServer ?? state.selectedServer;
    final side = sidebar;
    Widget view({double left = 0, double top = 0, double bottom = 0}) =>
        EarthView(
          nodes: buildNodes(state.servers, pings: state.pings),
          home: countryCentroid[state.origin.country] ?? homeFromClock(),
          selectedId: server?.id,
          onSelect: (id) => _pick(state, id),
          arc: _arcOf(state, server),
          inset: EdgeInsets.only(left: left),
          top: top,
          bottom: bottom,
        );
    if (side == null) {
      return LayoutBuilder(
        builder: (context, box) => ValueListenableBuilder(
          valueListenable: gap,
          builder: (context, r, _) => r == null
              ? view()
              : view(top: r.top, bottom: box.maxHeight - r.bottom),
        ),
      );
    }
    // Slides with the menu as it folds.
    return TweenAnimationBuilder<double>(
      tween: Tween(end: side),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      // The view switch and the status bar above, the panels below.
      builder: (context, left, _) =>
          view(left: left, top: 124, bottom: 285),
    );
  }
}

/// The detailed connect page: a live map with the route drawn on it, the
/// session summary across the top, and the security panel.
///
/// This is the default view. The simple orb page is still there for anyone who
/// wants it — see [Storage.detailedHome].
class DetailedHome extends StatelessWidget {
  const DetailedHome({
    super.key,
    required this.state,
    required this.onPickServer,
    this.overEarth = false,
  });

  final AppState state;
  final VoidCallback onPickServer;

  /// The Earth is already behind this page.
  final bool overEarth;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 820;
    return wide ? _wide(context) : _narrow(context);
  }

  // ── Shared pieces ──────────────────────────────────────────────────────────

  ServerConfig? get _server => state.activeServer ?? state.selectedServer;

  Widget _map(BuildContext context, {required bool cover}) {
    final server = _server;
    final nodes = buildNodes(state.servers, pings: state.pings);
    final home =
        countryCentroid[state.origin.country] ?? homeFromClock();

    return MapCanvas(
      nodes: nodes,
      home: home,
      selectedId: server?.id,
      onSelect: (id) => _pick(state, id),
      arc: _arcOf(state, server),
      followConnection: !cover,
      focusY: 0.42,
      showLabels: !cover,
      interactive: !cover,
      showZoomControls: false,
      showTooltip: !cover,
      cover: cover,
      // Desktop panes are far squarer than the world, so a plain fit left the
      // map as a strip with empty bands above and below it. A capped crop
      // trades the far edges of the Pacific — still reachable by dragging —
      // for a map that uses the page.
      maxCrop: cover ? 0.0 : 0.24,
      // The phone frames the two ends of the route rather than covering the
      // viewport, so the same connection looks the same on every handset —
      // a cover fit takes its scale from the aspect ratio, which is not a
      // property of the account. See [NaturalEarth.fitPoints].
      fitPoints: cover
          ? [home, ?(server == null ? null : serverCoords(server))]
          : const [],
    );
  }

  // ── Desktop / wide ─────────────────────────────────────────────────────────

  Widget _wide(BuildContext context) {
    return LayoutBuilder(builder: _stage);
  }

  Widget _stage(BuildContext context, BoxConstraints box) {
    final flags = overEarth && state.servers.length > 1
        ? _QuickServers(state: state, current: _server, onMore: onPickServer)
        : null;
    // Between the two panels when there is room, above the right one when not.
    final roomy = box.maxWidth >= 1010;
    return Stack(
      children: [
        // The map runs the full height of the stage and everything else floats
        // over it. Reserving a band for the status bar cost the map ~60px of
        // height for no reason — the bar is translucent and sits on top.
        if (!overEarth) Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(VeilRadius.lg),
              child: _map(context, cover: false),
            ),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          top: 8,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _StatusBar(state: state, server: _server, glass: overEarth),
              if (UpdateBanner.visibleFor(state)) ...[
                const SizedBox(height: 8),
                UpdateBanner(state: state),
              ],
              // The reason lives here, under the status bar. Without it the
              // page said "ERROR" in a pill and nothing else — the message was
              // only ever rendered on the simple orb layout.
              if (state.connectionError != null) ...[
                const SizedBox(height: 8),
                ErrorPanel(state: state),
              ],
            ],
          ),
        ),
        Positioned(
          left: 30,
          bottom: 30,
          child: SizedBox(width: 330, child: _ServerCard(state: state, server: _server, onTap: onPickServer, glass: overEarth)),
        ),
        if (flags != null && roomy)
          Positioned(
            left: 360,
            right: 330,
            bottom: 30,
            child: Center(child: flags),
          ),
        Positioned(
          right: 30,
          bottom: 30,
          child: SizedBox(
            width: 300,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (flags != null && !roomy) ...[
                  flags,
                  const SizedBox(height: 10),
                ],
                _SecurityPanel(state: state, glass: overEarth),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ── Phone / narrow ─────────────────────────────────────────────────────────

  Widget _narrow(BuildContext context) {
    final connected = state.isConnected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StatusBar(
            state: state, server: _server, compact: true, glass: overEarth),
        if (UpdateBanner.visibleFor(state)) ...[
          const SizedBox(height: 8),
          UpdateBanner(state: state, compact: true),
        ],
        const SizedBox(height: 8),
        Expanded(
          child: overEarth
              ? const _Gap()
              : ClipRRect(
                  borderRadius: BorderRadius.circular(VeilRadius.lg),
                  child: _map(context, cover: true),
                ),
        ),
        if (state.connectionError != null) ...[
          const SizedBox(height: 8),
          ErrorPanel(state: state, compact: true),
        ],
        const SizedBox(height: 8),
        _ServerCard(
            state: state,
            server: _server,
            onTap: onPickServer,
            compact: true,
            glass: overEarth),
        const SizedBox(height: 8),
        // The phone had no way to start a tunnel from this page at all: the
        // wide layout's button lives in the status bar, which is button-less
        // when compact.
        PrimaryActionButton(
          label: connected ? 'Disconnect' : 'Connect',
          busy: state.isBusyConnecting,
          danger: connected,
          onTap: state.toggleConnection,
          onCancel: state.disconnect,
        ),
        // Nothing to guard until there is a tunnel, and the Earth can use the
        // room. Held traffic is the exception: that has to be explained.
        _Rise(
          shown: connected || state.killSwitchEngaged,
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child:
                _SecurityPanel(state: state, compact: true, glass: overEarth),
          ),
        ),
      ],
    );
  }
}

/// Brings [child] up from the bottom edge, pushing what is above it out of the
/// way, and lets it sink back.
class _Rise extends StatefulWidget {
  const _Rise({required this.shown, required this.child});

  final bool shown;
  final Widget child;

  @override
  State<_Rise> createState() => _RiseState();
}

class _RiseState extends State<_Rise> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    value: widget.shown ? 1 : 0,
    duration: const Duration(milliseconds: 620),
    reverseDuration: const Duration(milliseconds: 420),
  );
  late final _room = CurvedAnimation(
      parent: _c,
      curve: Curves.easeInOutCubicEmphasized,
      reverseCurve: Curves.easeInOutCubic);
  // The room opens first and the panel arrives in it.
  late final _light = CurvedAnimation(
      parent: _c, curve: const Interval(0.3, 1, curve: Curves.easeOut));

  @override
  void didUpdateWidget(_Rise old) {
    super.didUpdateWidget(old);
    if (widget.shown == old.shown) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = widget.shown ? 1 : 0;
    } else {
      widget.shown ? _c.forward() : _c.reverse();
    }
  }

  @override
  void dispose() {
    _room.dispose();
    _light.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, child) => _c.isDismissed
            ? const SizedBox.shrink()
            : IgnorePointer(ignoring: !widget.shown, child: child),
        child: SizeTransition(
          sizeFactor: _room,
          axisAlignment: -1,
          child: FadeTransition(opacity: _light, child: widget.child),
        ),
      );
}

/// Leaves room for the Earth between the cards, and says where.
class _Gap extends StatefulWidget {
  const _Gap();

  @override
  State<_Gap> createState() => _GapState();
}

class _GapState extends State<_Gap> {
  void _measure() {
    if (!mounted) return;
    final me = context.findRenderObject();
    final page = HomeEarth.page.currentContext?.findRenderObject();
    if (me is! RenderBox || page is! RenderBox || !me.hasSize) return;
    HomeEarth.gap.value =
        me.localToGlobal(Offset.zero, ancestor: page) & me.size;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, _) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
        return const SizedBox.expand();
      });
}

// ── Status bar ───────────────────────────────────────────────────────────────

class _StatusBar extends StatelessWidget {
  const _StatusBar({
    required this.state,
    required this.server,
    this.compact = false,
    this.glass = false,
  });

  final AppState state;
  final ServerConfig? server;
  final bool compact;
  final bool glass;

  @override
  Widget build(BuildContext context) {
    final connected = state.isConnected;
    final busy = state.isBusyConnecting;
    final origin = state.origin;

    final route = server == null
        ? 'No location selected'
        : origin.country.isEmpty
            ? server!.city
            : '${countryName(origin.country)} → ${server!.city}';

    return _Glass(
      on: glass,
      solid: 0.86,
      shadow: false,
      padding: EdgeInsets.fromLTRB(compact ? 12 : 16, 12, compact ? 12 : 16, 12),
      child: Row(
        children: [
          _StatePill(state: state.vpnState),
          SizedBox(width: compact ? 10 : 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  route,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: VeilText.display(size: compact ? 14 : 16, weight: 600),
                ),
                const SizedBox(height: 3),
                _MetaLine(state: state, server: server, compact: compact),
              ],
            ),
          ),
          if (!compact) ...[
            const SizedBox(width: 12),
            _BarButton(
              label: connected ? 'Disconnect' : 'Connect',
              danger: connected,
              busy: busy,
              // Stopping is already a teardown; there is nothing to abandon.
              // Connecting is the one worth being able to walk away from.
              busyLabel: state.vpnState == VpnState.disconnecting
                  ? 'Stopping…'
                  : 'Cancel',
              onTap: state.vpnState == VpnState.disconnecting
                  ? null
                  : state.toggleConnection,
            ),
          ],
        ],
      ),
    );
  }
}

/// Session, public IP and protocol — the row under the route in the design.
class _MetaLine extends StatelessWidget {
  const _MetaLine({
    required this.state,
    required this.server,
    required this.compact,
  });

  final AppState state;
  final ServerConfig? server;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final connected = state.isConnected;

    // While the tunnel is up, the exit as read through it: the address in the
    // config is only where it is entered. While it is down, whatever the panel
    // saw us arrive from.
    final publicIp = connected
        ? (state.exit?.ip ?? (state.checkingExit ? '…' : '—'))
        : (state.origin.ip.isEmpty ? '—' : state.origin.ip);

    final stats = state.vpnStats;
    final items = <(String, String, Color?)>[
      ('Session', formatDuration(stats.duration), null),
      // How much has actually moved this session, not just how fast it is
      // moving right now — the speeds are already on the card below.
      (
        'Transferred',
        '↓ ${formatBytes(stats.downloadTotal)}  ↑ ${formatBytes(stats.uploadTotal)}',
        null
      ),
      ('Public IP', publicIp, null),
      if (server != null) ('Protocol', server!.protoLabel, null),
    ];

    return Wrap(
      spacing: 16,
      runSpacing: 2,
      children: [
        for (final (label, value, colour) in items)
          // Each pair is bounded by the wrap's line width, so a long hostname
          // has to be allowed to ellipsise rather than overflow the row.
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: compact ? 220 : 320),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label,
                    style: VeilText.ui(
                        size: compact ? 10.5 : 11.5, color: VeilColors.muted)),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: VeilText.mono(
                        size: compact ? 10.5 : 11.5,
                        color: colour ?? VeilColors.text2),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _StatePill extends StatelessWidget {
  const _StatePill({required this.state});

  final VpnState state;

  @override
  Widget build(BuildContext context) {
    final (label, colour) = switch (state) {
      VpnState.connected => ('CONNECTED', VeilColors.accent),
      VpnState.connecting => ('CONNECTING', VeilColors.warn),
      VpnState.disconnecting => ('STOPPING', VeilColors.warn),
      VpnState.error => ('ERROR', VeilColors.danger),
      VpnState.disconnected => ('OFFLINE', VeilColors.muted),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: colour.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(VeilRadius.pill),
        border: Border.all(color: colour.withValues(alpha: 0.32)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Dot(colour: colour, pulsing: state == VpnState.connecting),
          const SizedBox(width: 8),
          Text(label,
              style: VeilText.ui(
                  size: 11, weight: 700, color: colour, letterSpacing: 0.9)),
        ],
      ),
    );
  }
}

class _Dot extends StatefulWidget {
  const _Dot({required this.colour, this.pulsing = false});

  final Color colour;
  final bool pulsing;

  @override
  State<_Dot> createState() => _DotState();
}

class _DotState extends State<_Dot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    if (widget.pulsing) _c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _Dot old) {
    super.didUpdateWidget(old);
    if (widget.pulsing && !_c.isAnimating) {
      _c.repeat(reverse: true);
    } else if (!widget.pulsing && _c.isAnimating) {
      _c.stop();
      _c.value = 1;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final o = widget.pulsing ? 0.35 + 0.65 * _c.value : 1.0;
          return Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.colour.withValues(alpha: o),
              boxShadow: [
                BoxShadow(
                    color: widget.colour.withValues(alpha: 0.7 * o),
                    blurRadius: 8),
              ],
            ),
          );
        },
      );
}

class _BarButton extends StatelessWidget {
  const _BarButton({
    required this.label,
    required this.onTap,
    this.danger = false,
    this.busy = false,
    this.busyLabel = 'Working…',
  });

  final String label;
  final VoidCallback? onTap;
  final bool danger;
  final bool busy;
  final String busyLabel;

  @override
  Widget build(BuildContext context) {
    final colour = danger ? VeilColors.danger : VeilColors.accent;
    final foreground = danger ? colour : VeilColors.onAccent;
    return Clickable(
      enabled: onTap != null,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: danger ? colour.withValues(alpha: 0.12) : colour,
            border: Border.all(
                color: danger ? colour.withValues(alpha: 0.5) : colour),
            borderRadius: BorderRadius.circular(VeilRadius.sm),
          ),
          // The busy state keeps its words. It used to swap the label out for a
          // bare spinner, and the spinner took the theme's primary colour —
          // which is the accent, the same green the button is filled with. The
          // result was a blank green slab for as long as the handshake took,
          // reported as "the text disappears when I press connect".
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (busy) ...[
                SizedBox(
                  width: 13,
                  height: 13,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: foreground),
                ),
                const SizedBox(width: 8),
              ],
              Text(
                busy ? busyLabel : label,
                style: VeilText.ui(size: 13, weight: 600, color: foreground),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Server card ──────────────────────────────────────────────────────────────

class _ServerCard extends StatelessWidget {
  const _ServerCard({
    required this.state,
    required this.server,
    required this.onTap,
    this.compact = false,
    this.glass = false,
  });

  final bool compact;
  final bool glass;

  final AppState state;
  final ServerConfig? server;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = server;
    final down = formatSpeed(state.vpnStats.downloadSpeed);
    final up = formatSpeed(state.vpnStats.uploadSpeed);
    final ping = s == null ? null : state.pings[s.id];

    return _Panel(
      onTap: onTap,
      glass: glass,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              CountryFlagBox(
                country: s?.country ?? '',
                fallback: s == null ? '—' : s.name,
                width: 44,
                height: 34,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      s?.displayName ?? 'Choose a location',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: VeilText.display(size: 15, weight: 600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s == null
                          ? 'Tap to pick a server'
                          : [
                              if (s.place.isNotEmpty) s.place,
                              s.address,
                              if (ping != null && ping >= 0) '$ping ms',
                              if (s.load != null) '${s.load}% load',
                            ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: VeilText.ui(size: 11.5, color: VeilColors.muted),
                    ),
                  ],
                ),
              ),
              if (ping != null)
                Icon(Icons.circle, size: 8, color: pingColour(ping)),
            ],
          ),
          const SizedBox(height: 14),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SpeedTile(
                    label: 'Download',
                    value: down.value,
                    unit: down.unit,
                    icon: Icons.south_rounded,
                    color: VeilColors.accent,
                    spark: state.downHistory,
                    compact: true,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SpeedTile(
                    label: 'Upload',
                    value: up.value,
                    unit: up.unit,
                    icon: Icons.north_rounded,
                    color: VeilColors.upload,
                    spark: state.upHistory,
                    compact: true,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          ConnectionDetails.main(state, asSheet: compact),
        ],
      ),
    );
  }
}

// ── Security panel ───────────────────────────────────────────────────────────

/// Every guard, at a glance, in about a third of the height the stacked rows
/// took.
///
/// The full wording for each one lives in its tooltip: the panel's job on the
/// connect page is to say "all good" or "look here", not to be read line by
/// line.
class _SecurityPanel extends StatelessWidget {
  const _SecurityPanel(
      {required this.state, this.compact = false, this.glass = false});

  final AppState state;
  final bool compact;
  final bool glass;

  @override
  Widget build(BuildContext context) {
    final leaks = state.leaks;
    final connected = state.isConnected;
    final chips = <_GuardChip>[
      _GuardChip(
        label: 'Kill switch',
        detail: state.killSwitchEnabled
            ? (state.killSwitchEngaged
                ? (state.trafficHeld
                    ? 'Engaged — traffic held'
                    : 'Traffic could not be held')
                : 'On')
            : 'Off',
        tone: state.killSwitchEngaged
            ? (state.trafficHeld ? _Tone.warn : _Tone.bad)
            : state.killSwitchEnabled
                ? _Tone.good
                : _Tone.off,
      ),
      _GuardChip(
        label: 'DNS',
        detail: _dnsLabel(leaks.dns, connected),
        tone: _tone(leaks.dns),
      ),
      _GuardChip(
        label: 'IPv6',
        detail: _label(leaks.ipv6, connected, good: 'Blocked', bad: 'Leaking'),
        tone: _tone(leaks.ipv6),
      ),
      _GuardChip(
        label: 'WebRTC',
        detail:
            _label(leaks.webrtc, connected, good: 'Protected', bad: 'Exposed'),
        tone: _tone(leaks.webrtc),
      ),
      _GuardChip(
        label: 'Timezone',
        detail: leaks.timezoneDetail ??
            _label(leaks.timezone, connected,
                good: 'Consistent', bad: 'Mismatch'),
        tone: _tone(leaks.timezone),
      ),
      _GuardChip(
        label: 'Exit IP',
        detail: leaks.exitDetail ??
            _label(leaks.exitIp, connected, good: 'Hidden', bad: 'Exposed'),
        tone: _tone(leaks.exitIp),
      ),
      _GuardChip(
        label: 'LAN',
        detail: _label(leaks.lan, connected, good: 'Silent', bad: 'Announcing'),
        tone: _tone(leaks.lan),
      ),
      if (Storage.I.quicGuard)
        _GuardChip(
          label: 'QUIC',
          detail: _label(leaks.quic, connected,
              good: 'Forced to TCP', bad: 'Escaping'),
          tone: _tone(leaks.quic),
        ),
    ];

    final leaking = leaks.anyLeaking;

    return _Panel(
      glass: glass,
      padding: const EdgeInsets.fromLTRB(13, 10, 13, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text('SECURITY',
                  style: VeilText.ui(
                      size: 9.5,
                      weight: 700,
                      color: VeilColors.muted,
                      letterSpacing: 1.4)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  leaking
                      ? 'A guard is leaking'
                      : connected
                          ? 'All guards holding'
                          : 'Idle',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: VeilText.ui(
                    size: 9.5,
                    color: leaking ? VeilColors.danger : VeilColors.muted,
                  ),
                ),
              ),
              if (leaking)
                Icon(Icons.warning_amber_rounded,
                    size: 14, color: VeilColors.danger),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: chips),
          const SizedBox(height: 8),
          MergeSemantics(
            child: Row(
              children: [
                Expanded(
                  child: Text('Block ads & trackers',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          VeilText.ui(size: 11.5, color: VeilColors.text2)),
                ),
                const SizedBox(width: 8),
                VeilSwitch(
                  value: Storage.I.blockAds,
                  onChanged: state.setBlockAds,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static _Tone _tone(GuardState s) => switch (s) {
        GuardState.off => _Tone.off,
        GuardState.checking => _Tone.checking,
        GuardState.leaking => _Tone.bad,
        _ => _Tone.good,
      };

  static String _dnsLabel(GuardState s, bool connected) => switch (s) {
        GuardState.off => 'Off',
        GuardState.checking => connected ? 'Checking…' : 'Idle',
        GuardState.leaking => 'Leaking',
        GuardState.enforced => 'On, not verified',
        _ => 'Through tunnel',
      };

  static String _label(GuardState s, bool connected,
          {required String good, required String bad}) =>
      switch (s) {
        GuardState.off => 'Off',
        GuardState.checking => connected ? 'Checking…' : 'Idle',
        GuardState.leaking => bad,
        GuardState.enforced => 'On, not verified',
        _ => good,
      };
}

enum _Tone { good, bad, warn, off, checking }

class _GuardChip extends StatelessWidget {
  const _GuardChip({
    required this.label,
    required this.detail,
    required this.tone,
  });

  final String label;
  final String detail;
  final _Tone tone;

  @override
  Widget build(BuildContext context) {
    final colour = switch (tone) {
      _Tone.good => VeilColors.accent,
      _Tone.bad => VeilColors.danger,
      _Tone.warn => VeilColors.warn,
      _ => VeilColors.muted,
    };
    final icon = switch (tone) {
      _Tone.good => Icons.check_rounded,
      _Tone.bad => Icons.close_rounded,
      _Tone.warn => Icons.priority_high_rounded,
      _Tone.checking => Icons.more_horiz_rounded,
      _Tone.off => Icons.remove_rounded,
    };

    return Tooltip(
      message: '$label · $detail',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: colour.withValues(alpha: 0.10),
          border: Border.all(color: colour.withValues(alpha: 0.28)),
          borderRadius: BorderRadius.circular(VeilRadius.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 11, color: colour),
            const SizedBox(width: 5),
            Text(label,
                style: VeilText.ui(size: 10.5, weight: 600, color: colour)),
          ],
        ),
      ),
    );
  }
}

/// The frosted card the map's overlays sit in.
class _Panel extends StatelessWidget {
  const _Panel({
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.fromLTRB(15, 14, 15, 14),
    this.glass = false,
  });

  final bool glass;

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Clickable(enabled: onTap != null, child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: _Glass(on: glass, solid: 0.9, padding: padding, child: child),
      ));
}

/// The surface a panel is made of: nearly solid over the flat map, frosted
/// glass over the Earth.
class _Glass extends StatelessWidget {
  const _Glass({
    required this.on,
    required this.solid,
    required this.padding,
    required this.child,
    this.shadow = true,
  });

  final bool on;

  /// How opaque it is when it is not glass.
  final double solid;
  final EdgeInsets padding;
  final bool shadow;
  final Widget child;

  /// Frosting is the dearest thing on the page, and a phone runs on a battery.
  static final blurs = !Platform.isAndroid && !Platform.isIOS;

  @override
  Widget build(BuildContext context) {
    final round = BorderRadius.circular(VeilRadius.md);
    final drop = [
      BoxShadow(
        color: VeilColors.shadow(0.45),
        blurRadius: 34,
        // Under glass the shadow would show through and darken it, so there it
        // only runs around the outside.
        offset: on ? Offset.zero : const Offset(0, 14),
        blurStyle: on ? BlurStyle.outer : BlurStyle.normal,
      ),
    ];
    final body = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: VeilColors.surface.withValues(
            alpha: !on
                ? solid
                : blurs
                    ? VeilColors.glass
                    : 0.8),
        border: Border.all(
            color: on ? VeilColors.tint(0.10) : VeilColors.border),
        borderRadius: round,
        boxShadow: shadow && !on ? drop : null,
      ),
      child: child,
    );
    if (!on) return body;
    return DecoratedBox(
      decoration:
          BoxDecoration(borderRadius: round, boxShadow: shadow ? drop : null),
      child: ClipRRect(
        borderRadius: round,
        child: !blurs
            ? body
            : BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: body,
              ),
      ),
    );
  }
}

/// A row of flags to change server without leaving the page.
class _QuickServers extends StatelessWidget {
  const _QuickServers({
    required this.state,
    required this.current,
    required this.onMore,
  });

  final AppState state;
  final ServerConfig? current;
  final VoidCallback onMore;

  static const _most = 5;

  @override
  Widget build(BuildContext context) {
    final all = state.servers;
    final shown = all.take(all.length > _most ? _most - 1 : _most).toList();
    final now = current;
    // The one in use always has its place, wherever it is in the list.
    if (now != null && !shown.any((s) => s.id == now.id)) {
      shown[shown.length - 1] = now;
    }
    final more = all.length - shown.length;

    Widget cell({
      required String tip,
      required Widget child,
      required VoidCallback onTap,
      bool on = false,
    }) =>
        Tooltip(
          message: tip,
          child: Semantics(
            button: true,
            selected: on,
            label: tip,
            child: Clickable(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  width: 52,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: VeilColors.accent.withValues(alpha: on ? 0.22 : 0),
                    border: Border.all(
                        color:
                            VeilColors.accent.withValues(alpha: on ? 1 : 0),
                        width: 1.5),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: child,
                ),
              ),
            ),
          ),
        );

    return _Glass(
      on: true,
      solid: 0.9,
      padding: const EdgeInsets.all(5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final s in shown)
            cell(
              tip: s.displayName,
              on: s.id == now?.id,
              onTap: () => _pick(state, s.id),
              child: CountryFlagBox(
                  country: s.country, fallback: s.name, width: 30, height: 21),
            ),
          if (more > 0)
            cell(
              tip: 'All servers',
              onTap: onMore,
              child: Text('+$more',
                  style: VeilText.ui(
                      size: 12.5, weight: 700, color: VeilColors.text2)),
            ),
        ],
      ),
    );
  }
}
