import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../models/models.dart';
import '../../models/socks_proxy.dart';
import '../singbox_config.dart';
import 'ad_list.dart';
import 'core_manager.dart';
import 'core_traffic.dart';
import 'desktop_engine.dart';
import 'exit_lookup.dart';
import 'process_guard.dart';
import 'reachability.dart';
import 'vpn_engine.dart';

enum SocksStatus { stopped, starting, running, error }

/// Runs one core per [SocksProxy].
///
/// Separate processes rather than several listeners in one core: sing-box only
/// reads its config at start, so with a shared core every start, stop or port
/// change would drop the connections of all the others.
///
/// Nothing here touches the system proxy, the TUN device or the kill switch.
/// A port whose core is gone simply refuses connections.
class SocksPool extends ChangeNotifier {
  SocksPool({
    Future<String> Function(String explicitPath)? core,
    this.verify,
    this.findExit = ExitLookup.find,
  })
      : _resolveCore = core ?? _defaultCore;

  final Future<String> Function(String explicitPath) _resolveCore;

  /// Proves that a port carries traffic. Replaceable so tests need no internet.
  final Future<bool> Function(int port)? verify;

  final Future<ExitInfo?> Function({String? via, ExitInfo? previous}) findExit;

  /// Told what each port has just carried, in bytes.
  void Function(String id, int up, int down)? onTraffic;

  void Function(String id, ExitInfo exit)? onExit;

  /// Fires once a second while ports are running. Separate from this object's
  /// own notifications, which redraw the whole app.
  final ticks = ValueNotifier<int>(0);
  Timer? _ticker;

  /// Traffic since the port was last started.
  VpnStats statsOf(String id) => _runners[id]?.stats ?? VpnStats.zero;

  /// Where the port really comes out; null until that is known.
  ExitInfo? exitOf(String id) => _runners[id]?.exit;
  bool isCheckingExit(String id) => _runners[id]?.checkingExit ?? false;

  final _runners = <String, _Runner>{};
  Future<String>? _core;
  bool _closed = false;

  SocksStatus statusOf(String id) =>
      _runners[id]?.status ?? SocksStatus.stopped;

  /// Why the last start failed or the core died; null when there is nothing
  /// to report.
  String? errorOf(String id) => _runners[id]?.error;

  bool isActive(String id) =>
      statusOf(id) == SocksStatus.running ||
      statusOf(id) == SocksStatus.starting;

  Iterable<String> get activeIds => _runners.keys.where(isActive).toList();

  static Future<String> _defaultCore(String explicitPath) async =>
      await CoreManager.resolve(CoreKind.singbox, explicitPath) ??
      await CoreManager.download(CoreKind.singbox);

  /// Shared between simultaneous starts, so "start all" on a machine without a
  /// core downloads it once rather than once per port.
  Future<String> _coreFor(String explicitPath) =>
      _core ??= _resolveCore(explicitPath).whenComplete(() => _core = null);

  /// Starts [proxy], replacing whatever ran under the same id.
  Future<void> start(
      SocksProxy proxy, ServerConfig server, VpnEngineOptions options) async {
    if (_closed) return;
    final r = _runners.putIfAbsent(proxy.id, () => _Runner(proxy.id));
    final generation = ++r.generation;
    bool cancelled() => _closed || generation != r.generation;

    r.port = proxy.port;
    _set(r, SocksStatus.starting);
    // Outside the lock: killing the core is what makes an attempt that is
    // still waiting for its server give up at once.
    await r.guard.stop();
    await r.mutex.run(() async {
      if (cancelled()) return;
      String? error;
      try {
        error = await _bringUp(r, proxy, server, options, cancelled);
      } catch (e) {
        error = '$e'.replaceFirst('Exception: ', '');
      }
      if (cancelled()) {
        await r.guard.stop();
        return;
      }
      if (error != null) {
        await r.guard.stop();
        if (cancelled()) return;
        _set(r, SocksStatus.error, error);
      } else {
        r.startedAt = DateTime.now();
        r.stats = VpnStats.zero;
        r.exit = null;
        _set(r, SocksStatus.running);
        _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) => _tick());
        unawaited(checkExit(proxy.id));
      }
    });
  }

  Future<void> _tick() async {
    final running = [
      for (final e in _runners.entries)
        if (e.value.status == SocksStatus.running) e,
    ];
    if (running.isEmpty) {
      _ticker?.cancel();
      _ticker = null;
    }
    await Future.wait([for (final e in running) _measure(e.key, e.value)]);
    if (!_closed) ticks.value++;
  }

  Future<void> _measure(String id, _Runner r) async {
    final api = r.api;
    final j = await api?.connections();
    if (_closed || api != r.api || r.status != SocksStatus.running) return;
    final old = r.stats;
    final up = (j?['uploadTotal'] as num?)?.toInt() ?? old.uploadTotal;
    final down = (j?['downloadTotal'] as num?)?.toInt() ?? old.downloadTotal;
    final moved = (up: up - old.uploadTotal, down: down - old.downloadTotal);
    r.stats = VpnStats(
      uploadSpeed: max(0, moved.up),
      downloadSpeed: max(0, moved.down),
      uploadTotal: up,
      downloadTotal: down,
      duration: DateTime.now().difference(r.startedAt),
    );
    if (moved.up > 0 || moved.down > 0) onTraffic?.call(id, moved.up, moved.down);
    // An exit can change behind a server's back.
    if (DateTime.now().difference(r.exitAskedAt) >
        Duration(seconds: r.exit == null ? 20 : 120)) {
      unawaited(checkExit(id));
    }
  }

  /// Asks again where the port comes out.
  Future<void> checkExit(String id) async {
    final r = _runners[id];
    if (r == null || r.checkingExit || r.status != SocksStatus.running) return;
    final api = r.api;
    r.checkingExit = true;
    r.exitAskedAt = DateTime.now();
    ticks.value++;
    final found =
        await findExit(via: '127.0.0.1:${r.port}', previous: r.exit);
    r.checkingExit = false;
    if (_closed) return;
    if (r.status == SocksStatus.running) {
      // Restarted meanwhile: this answer may be the old location's.
      if (api != r.api) return checkExit(id);
      r.exit = found;
      if (found != null) onExit?.call(id, found);
    }
    ticks.value++;
  }

  /// Null when the port is up and carrying traffic, otherwise the reason.
  Future<String?> _bringUp(_Runner r, SocksProxy proxy, ServerConfig server,
      VpnEngineOptions o, bool Function() cancelled) async {
    if (!SingBoxConfigBuilder.supports(server)) {
      return '${server.protocol.toUpperCase()} over '
          '${server.network.toUpperCase()} is not supported by the desktop '
          'core. Pick another location.';
    }
    if (await _answers(proxy.port)) return _portTaken(proxy.port);

    final core = await _coreFor(o.corePath);
    if (cancelled()) return null;

    final api = r.api = CoreApi(await CoreApi.freePort());

    // The user's split and domain rules are left out on purpose: this port
    // promises one particular exit, whatever the main tunnel does.
    final json = SingBoxConfigBuilder(
      mode: TunnelMode.proxy,
      socksPort: proxy.port,
      httpPort: proxy.port,
      dnsServers: o.dnsServers,
      bypassLan: o.bypassLan,
      blockAds: proxy.blockAds,
      adList: proxy.blockAds ? await AdList.path() : null,
      dnsGuard: o.dnsGuard,
      ipv6Guard: o.ipv6Guard,
      webRtcGuard: o.webRtcGuard,
      lanGuard: o.lanGuard,
      quicGuard: o.quicGuard,
      clashApiPort: api.port,
      clashSecret: api.secret,
    ).buildJson(server);

    final dir = await getApplicationSupportDirectory();
    final file = File(
        '${dir.path}${Platform.pathSeparator}singbox-socks-${proxy.id}.json');
    try {
      await file.writeAsString(json, flush: true);
      if (cancelled()) return null;
      r.log.clear();
      final workDir = File(core).parent.path;
      await r.guard.run(
        core,
        ['run', '-c', file.path, '-D', workDir],
        workingDirectory: workDir,
        onOutput: r.addLog,
        onExit: (code) {
          r.exitCode = code;
          // While starting, the sequence below notices for itself.
          if (_closed || r.status != SocksStatus.running) return;
          _set(r, SocksStatus.error, _explain(r, proxy.port));
        },
      );

      final deadline = DateTime.now().add(const Duration(seconds: 12));
      var up = false;
      while (!up && r.guard.isRunning && DateTime.now().isBefore(deadline)) {
        up = await _answers(proxy.port);
        if (!up) await Future<void>.delayed(const Duration(milliseconds: 150));
      }
      if (cancelled()) return null;
      if (!up) {
        return r.guard.isRunning
            ? 'The core did not start listening on port ${proxy.port}.'
            : _explain(r, proxy.port);
      }
    } finally {
      // It holds the account's credentials, and the core has read it by now.
      try {
        await file.delete();
      } catch (_) {}
    }

    // A listening port only says the core started. Same proof the main tunnel
    // asks for.
    for (var attempt = 0; attempt < 3; attempt++) {
      if (cancelled()) return null;
      if (!r.guard.isRunning) return _explain(r, proxy.port);
      final ok = await (verify?.call(proxy.port) ??
          Reachability.online(
              timeout: const Duration(seconds: 6), via: proxy.address));
      if (ok) return r.guard.isRunning ? null : _explain(r, proxy.port);
      await Future<void>.delayed(const Duration(milliseconds: 800));
    }
    return 'Nothing gets through ${server.displayName}. The server may be '
        'down, or blocked from this network.';
  }

  /// Stops one port. The others are not involved.
  Future<void> stop(String id) async {
    final r = _runners[id];
    if (r == null) return;
    r.generation++;
    _set(r, SocksStatus.stopped);
    await r.guard.stop();
  }

  Future<void> stopAll() => Future.wait([for (final id in activeIds) stop(id)]);

  /// Stops [id] and leaves [reason] on its row: it may not, or can no longer,
  /// run.
  Future<void> fail(String id, String reason) async {
    final r = _runners.putIfAbsent(id, () => _Runner(id));
    r.generation++;
    _set(r, SocksStatus.error, reason);
    await r.guard.stop();
  }

  Future<void> remove(String id) async {
    await stop(id);
    _runners.remove(id);
  }

  /// The app is about to quit: no core may outlive it, not even one that is
  /// being started this very moment. Usable again afterwards, because a
  /// declined administrator prompt leaves the app running.
  Future<void> shutdown() async {
    final runners = _runners.values.toList();
    await stopAll();
    await Future.wait([for (final r in runners) r.mutex.run(() async {})])
        .timeout(const Duration(seconds: 5), onTimeout: () => const []);
  }

  void _set(_Runner r, SocksStatus status, [String? error]) {
    r.status = status;
    r.error = error;
    if (status != SocksStatus.running) {
      r.exit = null;
      r.stats = VpnStats.zero;
    }
    if (!_closed) notifyListeners();
  }

  String _explain(_Runner r, int port) {
    final tail = r.log.join('\n');
    final t = tail.toLowerCase();
    if (t.contains('address already in use') ||
        t.contains('only one usage of each socket address') ||
        t.contains('forbidden by its access permissions')) {
      return _portTaken(port);
    }
    return DesktopVpnEngine.diagnose(r.exitCode ?? 0, tail, TunnelMode.proxy);
  }

  static String _portTaken(int port) =>
      'Port $port is already in use by another program. Choose another port.';

  /// Connecting rather than binding: right after a stop, Windows can refuse to
  /// bind a port that is perfectly free.
  static Future<bool> _answers(int port) async {
    try {
      final s = await Socket.connect('127.0.0.1', port,
          timeout: const Duration(milliseconds: 400));
      s.destroy();
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  void dispose() {
    _closed = true;
    _ticker?.cancel();
    ticks.dispose();
    for (final r in _runners.values) {
      unawaited(r.guard.stop());
    }
    super.dispose();
  }
}

class _Runner {
  _Runner(String id)
      : guard = ProcessGuard(
          name: DesktopVpnEngine.coreProcessName,
          pidName: '${DesktopVpnEngine.coreProcessName}-socks-$id',
        );

  final ProcessGuard guard;
  final mutex = Mutex();
  final log = <String>[];

  SocksStatus status = SocksStatus.stopped;
  String? error;
  int? exitCode;

  int port = 0;
  CoreApi? api;
  VpnStats stats = VpnStats.zero;
  DateTime startedAt = DateTime.now();
  ExitInfo? exit;
  bool checkingExit = false;
  DateTime exitAskedAt = DateTime.now();

  /// Raised by every start and stop, so an attempt can tell it is outdated.
  int generation = 0;

  void addLog(String line) {
    log.add(line);
    if (log.length > 20) log.removeAt(0);
  }
}
