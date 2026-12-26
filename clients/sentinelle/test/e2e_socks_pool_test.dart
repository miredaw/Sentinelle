@Tags(['e2e'])
library;

// Several SOCKS5 ports on a real sing-box, without internet: the servers and
// the site they fetch are all on this machine. Set VEIL_CORE to the core.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:veil_client/models/models.dart';
import 'package:veil_client/models/socks_proxy.dart';
import 'package:veil_client/services/vpn/process_guard.dart';
import 'package:veil_client/services/vpn/socks_pool.dart';

import 'support/servers.dart';

void main() {
  final core = Platform.environment['VEIL_CORE'];
  if (core == null) {
    test('needs VEIL_CORE', () {}, skip: true);
    return;
  }
  late Directory dir;
  late HttpServer site;
  late Process server;
  late SocksPool pool;
  late ServerConfig s1, s2;

  /// Raw SOCKS5, so it is that protocol being checked and not the HTTP the
  /// port also speaks. Returns the address the site saw.
  Future<String?> via(int port) async {
    Socket? s;
    try {
      s = await Socket.connect('127.0.0.1', port,
          timeout: const Duration(seconds: 1));
      final got = <int>[];
      final done = s.listen(got.addAll).asFuture<void>();
      s.add([5, 1, 0]);
      await Future<void>.delayed(const Duration(milliseconds: 150));
      s.add([5, 1, 0, 1, 127, 0, 0, 1, site.port >> 8, site.port & 255]);
      await Future<void>.delayed(const Duration(milliseconds: 150));
      s.write('GET / HTTP/1.0\r\n\r\n');
      await done.timeout(const Duration(seconds: 4));
      if (got.length < 12 || got[0] != 5 || got[1] != 0) return null;
      final body = utf8.decode(got.sublist(12)).split('\r\n\r\n').last.trim();
      return body.isEmpty ? null : body;
    } catch (_) {
      return null;
    } finally {
      s?.destroy();
    }
  }

  setUp(() async {
    HttpOverrides.global = null;
    dir = Directory.systemTemp.createTempSync('veil-pool');
    PathProviderPlatform.instance = FakePaths(dir.path);
    site = await HttpServer.bind('127.0.0.1', 0);
    site.listen((r) => r.response
      ..write(r.connectionInfo!.remoteAddress.address)
      ..close());
    final cfg = File('${dir.path}/server.json');
    Map<String, Object> inbound(int i) => {
          'type': 'shadowsocks', 'tag': 'i$i', 'listen': '127.0.0.1',
          'listen_port': 28390 + i, 'method': 'aes-256-gcm', 'password': 'test',
        };
    cfg.writeAsStringSync(jsonEncode({
      'log': {'level': 'error'},
      'inbounds': [inbound(1), inbound(2)],
      'outbounds': [
        {'type': 'direct', 'tag': 'o1', 'inet4_bind_address': '127.0.0.21'},
        {'type': 'direct', 'tag': 'o2', 'inet4_bind_address': '127.0.0.22'},
      ],
      'route': {
        'rules': [
          {'inbound': 'i2', 'outbound': 'o2'}
        ],
        'final': 'o1',
      },
    }));
    server = await Process.start(core, ['run', '-c', cfg.path]);
    server.stdout.drain<void>();
    server.stderr.drain<void>();
    for (var i = 0; i < 40; i++) {
      try {
        (await Socket.connect('127.0.0.1', 28392)).destroy();
        break;
      } catch (_) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
    s1 = ssServer(1, '127.0.0.1', 28391);
    s2 = ssServer(2, '127.0.0.1', 28392);
    pool = SocksPool(verify: (port) async => await via(port) != null);
  });

  tearDown(() async {
    await pool.shutdown();
    pool.dispose();
    server.kill();
    await server.exitCode;
    await site.close(force: true);
    dir.deleteSync(recursive: true);
  });

  final o = testOptions(corePath: core);
  SocksProxy at(String id, int port) =>
      SocksProxy(id: id, port: port, serverUid: '');
  List<String> files(String ext) => [
        for (final f in dir.listSync())
          if (f.path.endsWith(ext)) f.uri.pathSegments.last,
      ]..sort();
  int pidOf(String id) => int.parse(
      File('${dir.path}/sing-box-socks-$id.pid').readAsStringSync().trim());

  test('each port has its own exit, and stops and starts alone', () async {
    await Future.wait([
      pool.start(at('a', 21811), s1, o),
      pool.start(at('b', 21812), s2, o),
      pool.start(at('c', 21813), s1, o),
    ]);
    expect(pool.activeIds.toSet(), {'a', 'b', 'c'},
        reason: '${pool.errorOf('a')} ${pool.errorOf('b')}');
    expect(await via(21811), '127.0.0.21');
    expect(await via(21812), '127.0.0.22');
    expect(await via(21813), '127.0.0.21');
    expect(files('.json'), ['server.json'], reason: 'credentials are removed');

    final others = [pidOf('b'), pidOf('c')];
    await pool.stop('a');
    expect(pool.statusOf('a'), SocksStatus.stopped);
    expect(await via(21811), isNull);
    expect(await via(21812), '127.0.0.22');

    // Same port again straight away, with the other location.
    await pool.start(at('a', 21811), s2, o);
    expect(pool.statusOf('a'), SocksStatus.running, reason: pool.errorOf('a'));
    expect(await via(21811), '127.0.0.22');
    expect([pidOf('b'), pidOf('c')], others, reason: 'never restarted');

    // One core dies by itself.
    Process.killPid(pidOf('b'), ProcessSignal.sigkill);
    for (var i = 0; i < 40 && pool.isActive('b'); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(pool.statusOf('b'), SocksStatus.error);
    expect(pool.errorOf('b'), isNotEmpty);
    expect(await via(21811), '127.0.0.22');
    expect(await via(21813), '127.0.0.21');

    await pool.shutdown();
    expect(pool.activeIds, isEmpty);
    expect(files('.pid'), isEmpty);
    expect(await via(21813), isNull);
  }, timeout: const Timeout(Duration(minutes: 1)));

  test('says why a port cannot start', () async {
    final squatter = await ServerSocket.bind('127.0.0.1', 21821);
    await pool.start(at('a', 21821), s1, o);
    expect(pool.statusOf('a'), SocksStatus.error);
    expect(pool.errorOf('a'), contains('already in use'));
    await squatter.close();

    // Nothing answers on that server port.
    await pool.start(at('b', 21822), ssServer(3, '127.0.0.1', 28399), o);
    expect(pool.statusOf('b'), SocksStatus.error);
    expect(pool.errorOf('b'), contains('Nothing gets through'));
    expect(await via(21822), isNull);
    expect(files('.pid'), isEmpty);
  }, timeout: const Timeout(Duration(minutes: 1)));

  test('a stop during start wins, and so does the last of many clicks',
      () async {
    final starting = pool.start(at('a', 21831), s1, o);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    await pool.stop('a');
    await starting;
    expect(pool.statusOf('a'), SocksStatus.stopped);
    expect(files('.pid'), isEmpty);
    expect(await via(21831), isNull);

    final all = <Future<void>>[];
    for (var i = 0; i < 5; i++) {
      all.add(pool.start(at('a', 21831), i.isEven ? s1 : s2, o));
      if (i < 4) all.add(pool.stop('a'));
      await Future<void>.delayed(const Duration(milliseconds: 40));
    }
    await Future.wait(all);
    expect(pool.statusOf('a'), SocksStatus.running, reason: pool.errorOf('a'));
    expect(await via(21831), '127.0.0.21');
    expect(files('.pid'), hasLength(1));

    // Quitting in the middle of a start leaves nothing behind.
    final late = pool.start(at('b', 21832), s1, o);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    await pool.shutdown();
    await late;
    expect(files('.pid'), isEmpty);
    expect(await via(21832), isNull);
  }, timeout: const Timeout(Duration(minutes: 1)));

  test('cores left by a crash are cleared at the next launch', () async {
    await pool.start(at('a', 21841), s1, o);
    await pool.start(at('b', 21842), s1, o);
    expect(await via(21842), '127.0.0.21');
    await ProcessGuard.sweepOrphans(const ['sing-box', 'xray']);
    expect(files('.pid'), isEmpty);
    expect(await via(21841), isNull);
    expect(await via(21842), isNull);
  }, timeout: const Timeout(Duration(minutes: 1)));
}
