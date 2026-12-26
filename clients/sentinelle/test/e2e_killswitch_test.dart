@TestOn('linux')
@Tags(['e2e'])
library;

// The VPN-mode kill switch against a real sing-box and a real TUN device.
//
// Needs root and a network namespace of its own — it takes the default route.
// tool/killswitch_e2e.sh builds both and runs this inside.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:veil_client/models/models.dart';
import 'package:veil_client/services/vpn/desktop_engine.dart';
import 'package:veil_client/services/vpn/leak_guard.dart';
import 'package:veil_client/services/vpn/reachability.dart';
import 'package:veil_client/services/vpn/vpn_engine.dart';

class _Paths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _Paths(this.dir);
  final String dir;
  @override
  Future<String?> getApplicationSupportPath() async => dir;
}

/// What another program on the machine sees: the address the web server says it
/// came from, or null when it gets nowhere.
Future<String?> other(String url) async {
  final r = await Process.run('curl', ['-s', '-m', '4', url]);
  final s = (r.stdout as String).trim();
  return s.isEmpty ? null : s;
}

void main() {
  final core = Platform.environment['VEIL_CORE'];
  final direct = Platform.environment['VEIL_DIRECT_IP'];

  test('holds, recovers, holds through a failed reconnect, lets go', () async {
    HttpOverrides.global = null;
    final dir = Directory.systemTemp.createTempSync('veil-ks');
    PathProviderPlatform.instance = _Paths(dir.path);

    final server = ServerConfig.fromJson({
      'id': 1, 'name': 'srv', 'country': 'DE', 'protocol': 'shadowsocks',
      'network': 'tcp', 'security': 'none', 'address': '203.0.113.5',
      'port': 8388,
      'outbound': {
        'protocol': 'shadowsocks',
        'settings': {
          'servers': [
            {'method': 'aes-256-gcm', 'password': 'test'}
          ]
        },
      },
    });
    final options = VpnEngineOptions(
      mode: TunnelMode.vpn, socksPort: 20808, httpPort: 20809,
      dnsServers: const ['1.1.1.1', '8.8.8.8'], bypassLan: false,
      blockAds: false, systemProxy: false, splitApps: const [],
      splitMode: SplitMode.all,
      forceTunnel: const RoutingRules(domains: [], ips: []),
      forceDirect: const RoutingRules(domains: [], ips: []),
      corePath: core!, quicGuard: true,
    );
    const web = 'http://203.0.113.10/ip';
    const named = 'http://site.example/ip';

    Future<void> until(bool Function() ok, String what) async {
      for (var i = 0; i < 100 && !ok(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
      expect(ok(), isTrue, reason: what);
    }

    Future<void> killCore() async {
      final pid = File('${dir.path}/sing-box.pid').readAsStringSync().trim();
      await Process.run('kill', ['-9', pid]);
    }

    expect(await other(web), direct, reason: 'the test network works');
    final e = DesktopVpnEngine();

    await e.connect(server, options);
    expect(e.state, VpnState.connected);
    expect(await other(web), isNot(anyOf(isNull, direct)));
    expect(await other(named), isNot(anyOf(isNull, direct)));

    final report = await LeakGuard.check(
        dnsEnabled: true, ipv6Enabled: false, webrtcEnabled: false,
        timezoneEnabled: false, lanEnabled: false, quicEnabled: true);
    expect(report.dns, GuardState.verified, reason: 'the core answers DNS');
    expect(report.quic, GuardState.verified);

    // The tunnel dies.
    await killCore();
    await until(() => e.state == VpnState.error, 'reported');
    expect(e.holdingClosed, isTrue, reason: e.log.join('\n'));
    expect(await other(web), isNull);
    expect(await other(named), isNull);
    // See DesktopVpnEngine._blockWarmUp; the app first asks after five seconds.
    await Future<void>.delayed(const Duration(seconds: 2));
    expect(await other(web), isNull, reason: 'still held once warmed up');
    expect(await Reachability.online(), isTrue,
        reason: 'the app itself must be able to see the network come back');

    // It comes back.
    await e.connect(server, options);
    expect(e.state, VpnState.connected);
    expect(e.holdingClosed, isFalse);
    expect(await other(web), isNot(anyOf(isNull, direct)));

    // It dies again, and this time the server is gone too.
    await killCore();
    await until(() => e.holdingClosed && e.state == VpnState.error, 'held');
    await File(Platform.environment['VEIL_SERVER_DOWN']!).create();
    await Future<void>.delayed(const Duration(seconds: 2));
    await expectLater(e.connect(server, options), throwsException);
    expect(e.holdingClosed, isTrue);
    expect(await other(web), isNull);

    // The user has had enough.
    await e.disconnect();
    expect(e.holdingClosed, isFalse);
    expect(await other(web), direct);
    expect(await other(named), direct);
    dir.deleteSync(recursive: true);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
