import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veil_client/models/models.dart';
import 'package:veil_client/models/sources.dart';
import 'package:veil_client/services/storage.dart';
import 'package:veil_client/services/vpn/exit_lookup.dart';
import 'package:veil_client/services/vpn/leak_guard.dart';
import 'package:veil_client/services/vpn/vpn_engine.dart';
import 'package:veil_client/state/app_state.dart';

import 'support/fake_engine.dart';
import 'support/servers.dart';

ExitInfo seenAt(String ip, String country, {double? lat, double? lon}) =>
    ExitInfo(ip: ip, country: country, lat: lat, lon: lon,
        checkedAt: DateTime.now());

void main() {
  test('reads both services, and nothing out of an error page', () {
    final t = ExitLookup.parseTrace('fl=1\nip=203.0.113.7\nloc=TR\n')!;
    expect((t.ip, t.country), ('203.0.113.7', 'TR'));
    expect(ExitLookup.parseTrace('ip=1.2.3.4\nloc=XX')!.country, '');
    expect(ExitLookup.parseTrace('<html>403</html>'), isNull);
    expect(ExitLookup.parseTrace(null), isNull);
    final g = ExitLookup.parseGeo('{"ip":"203.0.113.7","country_code":"TR",'
        '"city":"Istanbul","latitude":"41.01","longitude":"28.95",'
        '"organization_name":"LIGHT NODE LIMITED"}')!;
    expect((g.city, g.network, g.lat), ('Istanbul', 'LIGHT NODE LIMITED', 41.01));
    expect(ExitLookup.parseGeo('<html>'), isNull);
  });

  test('a program that comes out elsewhere is a leak', () {
    final tunnel = seenAt('203.0.113.7', 'TR');
    GuardState judge(ExitInfo? program) =>
        LeakGuard.judgeExit(tunnel: tunnel, program: program).state;
    expect(judge(seenAt('203.0.113.7', 'TR')), GuardState.verified);
    expect(judge(seenAt('5.5.5.5', 'IR')), GuardState.leaking);
    expect(judge(null), GuardState.verified);
    expect(LeakGuard.judgeExit(tunnel: null).state, GuardState.checking);
  });

  group('with an app', () {
    late FakeVpnEngine engine;
    late AppState state;
    var answer = seenAt('203.0.113.7', 'TR', lat: 41, lon: 29);

    Future<void> start(SourceKind kind, {String country = 'DE'}) async {
      Storage.resetForTests();
      SharedPreferences.setMockInitialValues({
        'guard_dns': false, 'guard_ipv6': false, 'guard_webrtc': false,
      });
      await Storage.init();
      engine = FakeVpnEngine();
      state = AppState(
          engine: engine, findExit: ({via, previous}) async => answer)
        ..authStage = AuthStage.loggedIn;
      state.seedSource(kind: kind, servers: [
        ServerConfig.fromJson(
            {...ssServer(1, '192.0.2.1', 443).toJson(), 'country': country}),
      ]);
      await state.connect();
      engine.emitState(VpnState.connected);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }

    test('a pasted config moves to where it really comes out', () async {
      await start(SourceKind.manual);
      expect(state.exit!.ip, '203.0.113.7');
      final s = state.servers.single;
      expect((s.country, s.lat, s.geoIsManual), ('TR', 41, false));
      expect(state.activeServer!.country, 'TR');

      // It follows the exit, until the user says otherwise.
      answer = seenAt('198.51.100.7', 'IR', lat: 35.7, lon: 51.4);
      await state.checkExit();
      await Future<void>.delayed(Duration.zero);
      expect(state.servers.single.country, 'IR');
      await state.setServerLocation(s, const GeoOverride(country: 'FR'));
      await state.checkExit();
      await Future<void>.delayed(Duration.zero);
      expect(state.servers.single.country, 'FR');
      state.dispose();
    });

    test('a panel account keeps the country its panel gives', () async {
      await start(SourceKind.account);
      expect(state.servers.single.country, 'DE');
      state.dispose();
    });

    test('usage adds up over connections and restarts', () async {
      await start(SourceKind.manual);
      Future<void> sample(int up, int down) async {
        engine.emitStats(VpnStats(uploadTotal: up, downloadTotal: down));
        await Future<void>.delayed(Duration.zero);
      }

      await sample(10, 100);
      await sample(15, 400);
      await sample(2, 50); // a new connection counts from zero
      expect(state.usedBy(), (up: 17, down: 450));
      await state.shutdown();
      final again = AppState(engine: FakeVpnEngine());
      expect(again.usedBy(), (up: 17, down: 450));
      again.dispose();
      state.dispose();
    });
  });
}
