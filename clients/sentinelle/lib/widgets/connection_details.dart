import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/vpn/exit_lookup.dart';
import '../services/vpn/vpn_engine.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'common.dart';

/// Where a connection really comes out and what it has carried: one line that
/// opens into the full list.
class ConnectionDetails extends StatefulWidget {
  const ConnectionDetails({
    super.key,
    required this.running,
    required this.exit,
    required this.checking,
    required this.expected,
    required this.stats,
    required this.used,
    required this.onCheck,
    this.showSpeed = false,
    this.asSheet = false,
  });

  /// The main connection's.
  ConnectionDetails.main(AppState state, {Key? key, bool asSheet = false})
      : this(
          key: key,
          running: state.isConnected,
          exit: state.exit,
          checking: state.checkingExit,
          expected: (state.activeServer ?? state.selectedServer)?.country ?? '',
          stats: state.vpnStats,
          used: state.usedBy(),
          onCheck: state.checkExit,
          asSheet: asSheet,
        );

  final bool running;
  final ExitInfo? exit;
  final bool checking;

  /// The country the config claims, to be compared with the real one.
  final String expected;
  final VpnStats stats;
  final ({int up, int down}) used;
  final VoidCallback onCheck;

  /// Puts the speeds on the closed line too, where nothing else shows them.
  final bool showSpeed;

  /// For places without room to grow: opens over the page instead.
  final bool asSheet;

  @override
  State<ConnectionDetails> createState() => _ConnectionDetailsState();
}

class _ConnectionDetailsState extends State<ConnectionDetails> {
  bool _open = false;

  /// Keeps an open sheet moving: it is not rebuilt together with this widget.
  final _changed = ValueNotifier<int>(0);

  @override
  void didUpdateWidget(ConnectionDetails old) {
    super.didUpdateWidget(old);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _changed.value++;
    });
  }

  @override
  void dispose() {
    _changed.dispose();
    super.dispose();
  }

  void _toggle() {
    if (!widget.asSheet) return setState(() => _open = !_open);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: VeilColors.surface,
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: ListenableBuilder(
            listenable: _changed,
            builder: (_, _) => mounted ? _details() : const SizedBox(),
          ),
        ),
      ),
    );
  }

  bool get _elsewhere {
    final seen = widget.exit?.country ?? '';
    return seen.isNotEmpty &&
        widget.expected.isNotEmpty &&
        seen != widget.expected.toUpperCase();
  }

  static String _speed(int bytesPerSecond) {
    final s = formatSpeed(bytesPerSecond);
    return '${s.value} ${s.unit}';
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            button: true,
            expanded: _open,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: _toggle,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
                child: _line(),
              ),
            ),
          ),
          if (_open)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 4, 2),
              child: _details(),
            ),
        ],
      );

  Widget _line() {
    final exit = widget.exit;
    final total = widget.used.up + widget.used.down;
    return Row(
      children: [
        if (exit != null) ...[
          CountryFlagBox(
              country: exit.country, width: 22, height: 16, radius: 3),
          const SizedBox(width: 9),
        ],
        Expanded(
          child: Text.rich(
            exit != null
                ? TextSpan(children: [
                    TextSpan(
                        text: exit.ip,
                        style: VeilText.mono(
                            size: 12, weight: 600, color: VeilColors.text)),
                    TextSpan(text: '  ${_place(exit)}'),
                  ])
                : TextSpan(
                    text: !widget.running
                        ? 'Exit IP and traffic'
                        : widget.checking
                            ? 'Reading the exit IP…'
                            : 'The exit IP could not be read'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: VeilText.ui(
                size: 12,
                color: _elsewhere ? VeilColors.warn : VeilColors.muted),
          ),
        ),
        const SizedBox(width: 10),
        if (widget.showSpeed && widget.running)
          Text(
              '↓ ${_speed(widget.stats.downloadSpeed)}  '
              '↑ ${_speed(widget.stats.uploadSpeed)}',
              style: VeilText.mono(size: 11.5, color: VeilColors.text2))
        else if (!widget.running && total > 0)
          Text('${formatBytes(total)} used',
              style: VeilText.mono(size: 11.5, color: VeilColors.muted)),
        const SizedBox(width: 4),
        Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
            size: 18, color: VeilColors.muted),
      ],
    );
  }

  static String _place(ExitInfo e) => [
        if (e.country.isNotEmpty) countryName(e.country),
        if (e.city.isNotEmpty && e.city != countryName(e.country)) e.city,
      ].join(', ');

  Widget _details() {
    final exit = widget.exit;
    final s = widget.stats;
    final used = widget.used;
    final at = exit == null ? null : TimeOfDay.fromDateTime(exit.checkedAt);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_elsewhere)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
                'This location says ${countryName(widget.expected)}, but '
                'sites see ${countryName(exit!.country)}.',
                style: VeilText.ui(
                    size: 11.5, color: VeilColors.warn, height: 1.4)),
          ),
        LayoutBuilder(
          builder: (context, box) {
            final columns = (box.maxWidth / 150).floor().clamp(2, 4);
            final width = (box.maxWidth - 14 * (columns - 1)) / columns;
            Widget cell(String label, String value) => SizedBox(
                  width: width,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label,
                          style: VeilText.ui(
                              size: 10.5, color: VeilColors.muted)),
                      const SizedBox(height: 2),
                      Tooltip(
                        message: value,
                        child: Text(value,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: VeilText.ui(
                                size: 12.5,
                                weight: 500,
                                color: VeilColors.text)),
                      ),
                    ],
                  ),
                );
            String or(String? v) => v == null || v.isEmpty ? '—' : v;
            return Wrap(
              spacing: 14,
              runSpacing: 10,
              children: [
                cell('Exit IP', or(exit?.ip)),
                cell('Seen in', or(exit == null ? null : _place(exit))),
                cell('Network', or(exit?.network)),
                cell('Connected for', formatDuration(s.duration)),
                cell('Download speed', _speed(s.downloadSpeed)),
                cell('Upload speed', _speed(s.uploadSpeed)),
                cell('Downloaded', formatBytes(s.downloadTotal)),
                cell('Uploaded', formatBytes(s.uploadTotal)),
                cell('Used so far', formatBytes(used.up + used.down)),
                cell('Of that, ↓ and ↑',
                    '${formatBytes(used.down)} / ${formatBytes(used.up)}'),
              ],
            );
          },
        ),
        if (widget.running)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                      widget.checking
                          ? 'Checking…'
                          : at == null
                              ? 'No answer through this connection'
                              : 'Checked at '
                                  '${at.hour.toString().padLeft(2, '0')}:'
                                  '${at.minute.toString().padLeft(2, '0')}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: VeilText.ui(size: 11, color: VeilColors.muted)),
                ),
                if (exit != null)
                  TextButton(
                    onPressed: () => copyToClipboard(
                        context, exit.ip, '${exit.ip} copied'),
                    child: Text('Copy IP',
                        style:
                            VeilText.ui(size: 11.5, color: VeilColors.accent)),
                  ),
                TextButton(
                  onPressed: widget.checking ? null : widget.onCheck,
                  child: Text('Check again',
                      style: VeilText.ui(
                          size: 11.5,
                          color: widget.checking
                              ? VeilColors.muted
                              : VeilColors.accent)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
