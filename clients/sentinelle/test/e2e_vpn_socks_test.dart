@TestOn('linux')
@Tags(['e2e'])
library;

// VPN mode with split tunnelling, per-app tunnels and SOCKS5 ports all at
// once, on a real TUN device. Run it with
//   sudo tool/killswitch_e2e.sh /path/to/sing-box test/e2e_vpn_socks_test.dart

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:veil_client/models/socks_proxy.dart';
import 'package:veil_client/services/vpn/ad_list.dart';
import 'package:veil_client/services/vpn/desktop_engine.dart';
import 'package:veil_client/services/vpn/socks_pool.dart';
import 'package:veil_client/services/vpn/vpn_engine.dart';

import 'support/servers.dart';

const exit1 = '203.0.113.21', exit2 = '203.0.113.22', exit3 = '203.0.113.23';

void main() {
  final core = Platform.environment['VEIL_CORE'];
  final direct = Platform.environment['VEIL_DIRECT_IP']!;

  test('every split mode, with and without SOCKS5 ports', () async {
    HttpOverrides.global = null;
    final dir = Directory.systemTemp.createTempSync('veil-vs');
    PathProviderPlatform.instance = FakePaths(dir.path);
    // The core goes by the name of the executable, so each "app" is a copy.
    for (final app in ['listed', 'pinned', 'plain']) {
      await Process.run('cp', ['/usr/bin/curl', '${dir.path}/$app']);
    }

    Future<String?> seen(String app, {int? via}) async {
      final r = await Process.run('${dir.path}/$app', [
        '-s', '-m', '5',
        if (via != null) ...['--socks5-hostname', '127.0.0.1:$via'],
        'http://site.example/ip',
      ]);
      final s = (r.stdout as String).trim();
      return s.isEmpty ? null : s;
    }

    final s1 = ssServer(1, '203.0.113.5', 8388);
    final s2 = ssServer(2, '203.0.113.5', 8389);
    // By name, as most real servers are: its lookup has to work beside a TUN.
    final s3 = ssServer(3, 'srv.example', 8390);
    // Ad blocking is on where it could get in the way of the other rules.
    AdList.override = File('assets/ads.srs').absolute.path;
    const a =
        SocksProxy(id: 'a', port: 20811, serverUid: '', blockAds: true);
    const b = SocksProxy(id: 'b', port: 20812, serverUid: '');

    final engine = DesktopVpnEngine();
    final pool = SocksPool();
    expect(await seen('plain'), direct, reason: 'the test network works');

    VpnEngineOptions vpn(SplitMode mode, bool beside) => testOptions(
          mode: TunnelMode.vpn,
          corePath: core!,
          splitMode: mode,
          splitApps: mode == SplitMode.all ? const [] : const ['listed'],
          appRoutes: [AppRoute(processes: const ['pinned'], server: s2)],
          coresBeside: beside,
          blockAds: true,
        );

    Future<void> checkApps(SplitMode mode, String when) async {
      final expected = switch (mode) {
        SplitMode.all => (exit1, exit1),
        SplitMode.exceptListed => (direct, exit1),
        SplitMode.onlyListed => (exit1, direct),
      };
      // See DesktopVpnEngine._reopenUnidentified.
      for (var i = 0; i < 20 && await seen('pinned') != exit2; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
      expect(await seen('listed'), expected.$1, reason: '$mode listed $when');
      expect(await seen('plain'), expected.$2, reason: '$mode plain $when');
      expect(await seen('pinned'), exit2, reason: '$mode pinned $when');
    }

    for (final mode in SplitMode.values) {
      for (final beside in [false, true]) {
        await engine.connect(s1, vpn(mode, beside));
        expect(engine.state, VpnState.connected);
        // Where the app reads the exit: the tunnel's, whatever the split.
        expect(await seen('plain', via: int.parse(engine.exitProbe!.split(':').last)),
            exit1, reason: '$mode');
        await checkApps(mode, 'before, rule $beside');

        await Future.wait([
          pool.start(a, s3, testOptions(corePath: core!)),
          pool.start(b, s2, testOptions(corePath: core)),
        ]);
        expect(pool.statusOf('a'), SocksStatus.running, reason: pool.errorOf('a'));
        expect(pool.statusOf('b'), SocksStatus.running, reason: pool.errorOf('b'));
        await checkApps(mode, 'with ports, rule $beside');
        // Whoever uses the port gets the port's exit, whatever its own rule.
        for (final app in ['listed', 'pinned', 'plain']) {
          expect(await seen(app, via: 20811), exit3, reason: '$mode $app');
          expect(await seen(app, via: 20812), exit2, reason: '$mode $app');
        }

        await pool.stop('a');
        expect(await seen('plain', via: 20811), isNull);
        expect(await seen('plain', via: 20812), exit2);
        expect(engine.state, VpnState.connected);
        await checkApps(mode, 'one port stopped, rule $beside');
        await pool.stop('b');
        // ignore: avoid_print
        print('$mode, rule $beside: ok');
      }
    }

    // A connection that got in before the rules worked does not stay on the
    // wrong exit, and one that was right from the start is left alone.
    for (final mode in SplitMode.values) {
      await engine.connect(s1, vpn(mode, true));
      Future<ProcessResult> slow() => Process.run('${dir.path}/pinned',
          ['-s', '-m', '9', 'http://site.example/slow']);
      final early = slow();
      await Future<void>.delayed(const Duration(milliseconds: 2200));
      final later = slow();
      final e = await early, l = await later;
      final early1 = (e.stdout as String).trim().split(' ');
      final later1 = (l.stdout as String).trim().split(' ');
      // The site repeats the address sixty times, over six seconds.
      if (early1.first != exit2) {
        expect(early1.length, lessThan(50),
            reason: '$mode: stayed on ${early1.first}');
      }
      expect(later1.first, exit2);
      expect(later1, hasLength(60), reason: '$mode: a good one was cut');
      // ignore: avoid_print
      print('$mode: early one began on ${early1.first}, '
          'closed after ${early1.length} of 60');
    }
    await engine.disconnect();

    // A port outlives the VPN going down and coming back.
    await pool.start(a, s3, testOptions(corePath: core!));
    expect(await seen('plain', via: 20811), exit3);
    await engine.disconnect();
    expect(await seen('plain'), direct);
    expect(await seen('plain', via: 20811), exit3, reason: 'VPN off');
    await engine.connect(s1, vpn(SplitMode.exceptListed, true));
    expect(await seen('plain', via: 20811), exit3, reason: 'VPN on again');
    await checkApps(SplitMode.exceptListed, 'after reconnect');

    // The kill switch still closes everything else when the VPN's core dies,
    // and it is the VPN's core that is being watched, not a port's.
    final pid = File('${dir.path}/sing-box.pid').readAsStringSync().trim();
    await Process.run('kill', ['-9', pid]);
    for (var i = 0; i < 60 && !(engine.holdingClosed && engine.state == VpnState.error); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    expect(engine.holdingClosed, isTrue);
    await Future<void>.delayed(const Duration(seconds: 2));
    expect(await seen('plain'), isNull);
    // Its own exit or nothing, never the open connection.
    final held = await seen('plain', via: 20811);
    expect(held, anyOf(isNull, exit3));
    // ignore: avoid_print
    print('port during the kill switch: $held');

    await engine.disconnect();
    await pool.shutdown();
    expect(await seen('plain'), direct);
    final left = await Process.run('pgrep', ['-af', dir.path]);
    expect((left.stdout as String).trim(), isEmpty);
    dir.deleteSync(recursive: true);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
