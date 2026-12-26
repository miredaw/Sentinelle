import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/models.dart';
import '../models/socks_proxy.dart';
import '../services/vpn/socks_pool.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/connection_details.dart';
import '../widgets/server_picker.dart';
import 'shell.dart' show mobileTabBarClearance;

/// Several local SOCKS5 ports, each with its own location and its own switch.
class SocksScreen extends StatelessWidget {
  const SocksScreen({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final proxies = state.socksProxies;
    final active = state.socksPool.activeIds.length;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
            16, 10, 16, wide ? 24 : mobileTabBarClearance(context)),
        children: [
          Row(
            children: [
              Expanded(
                child: Text('SOCKS5 ports',
                    style: VeilText.display(size: 20, weight: 600)),
              ),
              if (active > 0)
                TextButton(
                  onPressed: state.socksPool.stopAll,
                  child: Text('Stop all',
                      style: VeilText.ui(size: 12.5, color: VeilColors.danger)),
                ),
              if (active < proxies.length)
                TextButton(
                  onPressed: state.startAllSocksProxies,
                  child: Text('Start all',
                      style: VeilText.ui(size: 12.5, color: VeilColors.accent)),
                ),
              const SizedBox(width: 6),
              FilledButton.icon(
                onPressed: state.socksServers.isEmpty ? null : () => _add(context),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('Add ports'),
                style: FilledButton.styleFrom(
                  backgroundColor: VeilColors.accent,
                  foregroundColor: VeilColors.onAccent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Set a program\'s proxy to one of these addresses and it comes out '
            'of that location. They do not need the main connection, and they '
            'stop when the app closes.',
            style: VeilText.ui(size: 12, color: VeilColors.muted, height: 1.5),
          ),
          if (proxies.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text('Block ads on all ports',
                    style: VeilText.ui(size: 12.5, color: VeilColors.text2)),
                const SizedBox(width: 9),
                VeilSwitch(
                  value: proxies.every((p) => p.blockAds),
                  onChanged: (on) =>
                      state.setSocksAdBlock(proxies.map((p) => p.id), on),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          if (proxies.isEmpty)
            VeilCard(
              padding: const EdgeInsets.symmetric(vertical: 44, horizontal: 20),
              child: Column(
                children: [
                  Icon(Icons.lan_rounded, size: 30, color: VeilColors.muted),
                  const SizedBox(height: 12),
                  Text('No ports yet',
                      style: VeilText.ui(size: 14, weight: 600)),
                  const SizedBox(height: 4),
                  Text(
                      state.socksServers.isEmpty
                          ? 'Add an account or a config first.'
                          : 'Choose how many you want and where they start.',
                      style: VeilText.ui(size: 12, color: VeilColors.muted)),
                ],
              ),
            )
          else
            for (final p in proxies)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _ProxyRow(key: ValueKey(p.id), state: state, proxy: p),
              ),
        ],
      ),
    );
  }

  Future<void> _add(BuildContext context) async {
    final r = await showDialog<_NewPorts>(
      context: context,
      builder: (_) => _AddDialog(state: state),
    );
    if (r == null) return;
    await state.addSocksProxies(r.ports, r.servers, blockAds: r.blockAds);
  }
}

class _ProxyRow extends StatelessWidget {
  const _ProxyRow({super.key, required this.state, required this.proxy});

  final AppState state;
  final SocksProxy proxy;

  @override
  Widget build(BuildContext context) {
    final pool = state.socksPool;
    final status = pool.statusOf(proxy.id);
    final error = pool.errorOf(proxy.id);
    final server = state.socksServerOf(proxy);
    final (label, colour) = switch (status) {
      SocksStatus.running => ('Running', VeilColors.accent),
      SocksStatus.starting => ('Starting…', VeilColors.warn),
      SocksStatus.error => ('Not running', VeilColors.danger),
      SocksStatus.stopped => ('Stopped', VeilColors.muted),
    };

    return VeilCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Tooltip(
                message: 'Copy address',
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => copyToClipboard(
                      context, proxy.address, '${proxy.address} copied'),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(proxy.address,
                            style: VeilText.mono(size: 13.5, weight: 600)),
                        const SizedBox(width: 7),
                        Icon(Icons.copy_rounded,
                            size: 13, color: VeilColors.muted),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Tooltip(
                  message: 'Change location',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => _changeServer(context, server),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 6),
                      child: Row(
                        children: [
                          if (server != null) ...[
                            CountryFlagBox(
                                country: server.country,
                                fallback: server.displayName,
                                width: 22,
                                height: 16,
                                radius: 3),
                            const SizedBox(width: 9),
                          ],
                          Flexible(
                            child: Text(
                              server?.displayName ?? 'Choose a location',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: VeilText.ui(
                                  size: 13,
                                  weight: 500,
                                  color: server == null
                                      ? VeilColors.warn
                                      : VeilColors.text),
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(Icons.expand_more_rounded,
                              size: 16, color: VeilColors.muted),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _AdChip(
                on: proxy.blockAds,
                onTap: () =>
                    state.setSocksAdBlock([proxy.id], !proxy.blockAds),
              ),
              const SizedBox(width: 12),
              Text(label,
                  style: VeilText.ui(size: 12, weight: 600, color: colour)),
              const SizedBox(width: 12),
              Semantics(
                label: 'Port ${proxy.port}',
                toggled: pool.isActive(proxy.id),
                child: VeilSwitch(
                  value: pool.isActive(proxy.id),
                  onChanged: (on) => on
                      ? state.startSocksProxy(proxy.id)
                      : state.stopSocksProxy(proxy.id),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Change port',
                onPressed: () => _changePort(context),
                icon: const Icon(Icons.edit_rounded, size: 16),
                color: VeilColors.text2,
              ),
              IconButton(
                tooltip: 'Remove',
                onPressed: () => state.removeSocksProxy(proxy.id),
                icon: const Icon(Icons.close_rounded, size: 17),
                color: VeilColors.text2,
              ),
            ],
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 2, 4, 4),
              child: Text(error,
                  style: VeilText.ui(
                      size: 11.5, color: VeilColors.danger, height: 1.45)),
            ),
          ValueListenableBuilder(
            valueListenable: pool.ticks,
            builder: (_, _, _) => ConnectionDetails(
              running: status == SocksStatus.running,
              exit: pool.exitOf(proxy.id),
              checking: pool.isCheckingExit(proxy.id),
              expected: server?.country ?? '',
              stats: pool.statsOf(proxy.id),
              used: state.usedBy(proxy.id),
              onCheck: () => pool.checkExit(proxy.id),
              showSpeed: true,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _changeServer(BuildContext context, ServerConfig? now) async {
    final s = await pickServer(
      context,
      servers: state.socksServers,
      title: 'Where should port ${proxy.port} come out?',
      current: now,
    );
    if (s != null && s.uid != proxy.serverUid) {
      await state.updateSocksProxy(proxy.id, server: s);
    }
  }

  Future<void> _changePort(BuildContext context) async {
    final value = await promptForText(
      context,
      title: 'Port',
      initial: '${proxy.port}',
      numeric: true,
    );
    if (value == null || !context.mounted) return;
    final port = int.tryParse(value);
    if (port == proxy.port) return;
    final problem = state.socksPortProblem(port, id: proxy.id);
    if (problem != null) {
      showVeilToast(context, problem, error: true);
      return;
    }
    await state.updateSocksProxy(proxy.id, port: port);
  }
}

class _AdChip extends StatelessWidget {
  const _AdChip({required this.on, required this.onTap});

  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: on ? 'Stop blocking ads here' : 'Block ads on this port',
        child: InkWell(
          borderRadius: BorderRadius.circular(VeilRadius.pill),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: on
                  ? VeilColors.accent.withValues(alpha: 0.14)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(VeilRadius.pill),
              border: Border.all(
                  color: on
                      ? VeilColors.accent.withValues(alpha: 0.4)
                      : VeilColors.border),
            ),
            child: Text(on ? 'Ads blocked' : 'Ads allowed',
                style: VeilText.ui(
                    size: 11.5,
                    weight: 500,
                    color: on ? VeilColors.accent : VeilColors.muted)),
          ),
        ),
      );
}

typedef _NewPorts = ({
  List<int> ports,
  List<ServerConfig> servers,
  bool blockAds,
});

class _AddDialog extends StatefulWidget {
  const _AddDialog({required this.state});
  final AppState state;

  @override
  State<_AddDialog> createState() => _AddDialogState();
}

class _AddDialogState extends State<_AddDialog> {
  /// Each port is a process of its own, at roughly 40 MB.
  static const _most = 20;

  AppState get _state => widget.state;

  final _count = TextEditingController(text: '1');
  late final _first = TextEditingController(
      text: '${_state.freeSocksPorts(10811, 1).firstOrNull ?? ''}');

  /// Null hands out all locations in turn.
  late ServerConfig? _server = _state.socksServers.firstWhere(
      (s) => s.uid == _state.selectedServer?.uid,
      orElse: () => _state.socksServers.first);

  /// Follows the ports already there, or the main connection for the first.
  late bool _blockAds = _state.socksProxies.isEmpty
      ? _state.engineOptions.blockAds
      : _state.socksProxies.every((p) => p.blockAds);

  @override
  void dispose() {
    _count.dispose();
    _first.dispose();
    super.dispose();
  }

  int get _wanted => int.tryParse(_count.text) ?? 0;

  String? get _countProblem => _wanted < 1 || _wanted > _most
      ? 'Enter a number between 1 and $_most.'
      : null;

  /// Only the first port has to be free. Taken ones after it are skipped, and
  /// the line under the fields shows what that comes to.
  String? get _portProblem =>
      _state.socksPortProblem(int.tryParse(_first.text));

  List<int> get _ports => _countProblem != null || _portProblem != null
      ? const []
      : _state.freeSocksPorts(int.parse(_first.text), _wanted);

  void _save() {
    final ports = _ports;
    if (ports.isEmpty) return;
    final one = _server;
    Navigator.pop<_NewPorts>(context, (
      ports: ports,
      servers: one == null ? _state.socksServers : [one],
      blockAds: _blockAds,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final ports = _ports;
    final server = _server;
    return AlertDialog(
      backgroundColor: VeilColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(VeilRadius.lg),
        side: BorderSide(color: VeilColors.border),
      ),
      title: Text('Add SOCKS5 ports',
          style: VeilText.display(size: 17, weight: 600)),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _field('How many', _count, _countProblem)),
                const SizedBox(width: 12),
                Expanded(child: _field('First port', _first, _portProblem)),
              ],
            ),
            const SizedBox(height: 14),
            Text('Location',
                style: VeilText.ui(size: 12, color: VeilColors.text2)),
            const SizedBox(height: 6),
            VeilCard(
              radius: VeilRadius.md,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              color: VeilColors.surface2,
              onTap: () async {
                final s = await pickServer(
                  context,
                  servers: _state.socksServers,
                  title: 'Location',
                  current: server,
                );
                if (s != null && mounted) setState(() => _server = s);
              },
              child: Row(
                children: [
                  Expanded(
                    child: Text(server?.displayName ?? 'All locations in turn',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: VeilText.ui(size: 13, weight: 500)),
                  ),
                  Icon(Icons.expand_more_rounded,
                      size: 17, color: VeilColors.muted),
                ],
              ),
            ),
            if (_wanted > 1 && _state.socksServers.length > 1) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text('A different location for each port',
                        style: VeilText.ui(size: 12.5)),
                  ),
                  VeilSwitch(
                    value: server == null,
                    onChanged: (on) => setState(() =>
                        _server = on ? null : _state.socksServers.first),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text('Block ads', style: VeilText.ui(size: 12.5)),
                ),
                VeilSwitch(
                  value: _blockAds,
                  onChanged: (on) => setState(() => _blockAds = on),
                ),
              ],
            ),
            if (ports.length > 1) ...[
              const SizedBox(height: 12),
              Text('Ports: ${ports.join(', ')}',
                  style: VeilText.mono(size: 11.5, color: VeilColors.muted)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: TextButton.styleFrom(foregroundColor: VeilColors.muted),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: ports.isEmpty ? null : _save,
          style: FilledButton.styleFrom(
              backgroundColor: VeilColors.accent,
              foregroundColor: VeilColors.onAccent),
          child: const Text('Add'),
        ),
      ],
    );
  }

  Widget _field(String label, TextEditingController c, String? problem) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: VeilText.ui(size: 12, color: VeilColors.text2)),
          const SizedBox(height: 6),
          TextField(
            key: ValueKey(label),
            controller: c,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _save(),
            style: VeilText.mono(size: 13),
            decoration: InputDecoration(errorText: problem, errorMaxLines: 3),
          ),
        ],
      );
}
