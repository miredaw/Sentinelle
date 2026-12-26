import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veil_client/models/models.dart';
import 'package:veil_client/models/socks_proxy.dart';
import 'package:veil_client/screens/socks_screen.dart';
import 'package:veil_client/services/singbox_config.dart';
import 'package:veil_client/services/storage.dart';
import 'package:veil_client/services/vpn/socks_pool.dart';
import 'package:veil_client/services/vpn/vpn_engine.dart';
import 'package:veil_client/state/app_state.dart';
import 'package:veil_client/theme.dart';
import 'package:veil_client/widgets/common.dart';

import 'support/fake_engine.dart';
import 'support/servers.dart';

class FakePool extends SocksPool {
  final running = <String, (SocksProxy, ServerConfig)>{};
  final errors = <String, String>{};
  int starts = 0;

  @override
  SocksStatus statusOf(String id) => running.containsKey(id)
      ? SocksStatus.running
      : errors.containsKey(id)
          ? SocksStatus.error
          : SocksStatus.stopped;
  @override
  String? errorOf(String id) => errors[id];
  @override
  Iterable<String> get activeIds => running.keys.toList();
  @override
  Future<void> start(SocksProxy p, ServerConfig s, VpnEngineOptions o) async {
    starts++;
    errors.remove(p.id);
    running[p.id] = (p, s);
    notifyListeners();
  }

  @override
  Future<void> stop(String id) async {
    running.remove(id);
    errors.remove(id);
    notifyListeners();
  }

  @override
  Future<void> fail(String id, String reason) async {
    running.remove(id);
    errors[id] = reason;
    notifyListeners();
  }
}

void main() {
  late FakePool pool;
  late AppState state;

  setUp(() async {
    Storage.resetForTests();
    SharedPreferences.setMockInitialValues({});
    await Storage.init();
    pool = FakePool();
    state = AppState(engine: FakeVpnEngine(), socksPool: pool)
      ..authStage = AuthStage.loggedIn;
    state.seedSource(servers: [
      ssServer(1, '192.0.2.1', 443, name: 'Berlin'),
      ssServer(2, '192.0.2.2', 443, name: 'Istanbul'),
      ssServer(3, '192.0.2.3', 443, name: 'Tehran'),
    ]);
  });

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(810, 660);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildVeilTheme(Brightness.dark),
      home: Scaffold(
        body: ListenableBuilder(
            listenable: state, builder: (_, _) => SocksScreen(state: state)),
      ),
    ));
  }

  Future<void> add(WidgetTester tester,
      {required String count, String? port, bool spread = false}) async {
    await tester.tap(find.text('Add ports'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('How many')), count);
    if (port != null) {
      await tester.enterText(find.byKey(const ValueKey('First port')), port);
    }
    await tester.pumpAndSettle();
    if (spread) {
      final row = find.ancestor(
          of: find.text('A different location for each port'),
          matching: find.byType(Row));
      await tester.tap(find
          .descendant(of: row.first, matching: find.byType(GestureDetector))
          .last);
      await tester.pumpAndSettle();
      expect(find.text('All locations in turn'), findsOneWidget);
    }
    await tester.tap(find.widgetWithText(FilledButton, 'Add'));
    await tester.pumpAndSettle();
  }

  testWidgets('count, first port and spread are respected', (tester) async {
    await pump(tester);
    await add(tester, count: '4', port: '12000', spread: true);
    expect(tester.takeException(), isNull);
    expect(state.socksProxies.map((p) => p.port), [12000, 12001, 12002, 12003]);
    expect(state.socksProxies.map((p) => state.socksServerOf(p)!.name),
        ['Berlin', 'Istanbul', 'Tehran', 'Berlin']);
    expect(find.text('Stopped'), findsNWidgets(4));
    expect(pool.starts, 0, reason: 'adding does not start');

    // The next batch steps around ports that are taken.
    await add(tester, count: '2', port: '11999');
    expect(state.socksProxies.skip(4).map((p) => p.port), [11999, 12004]);
  });

  testWidgets('starts and stops one, some or all', (tester) async {
    await state.addSocksProxies([12000, 12001], state.socksServers);
    final ids = state.socksProxies.map((p) => p.id).toList();
    await pump(tester);

    await tester.tap(find.bySemanticsLabel('Port 12001'));
    await tester.pumpAndSettle();
    expect(pool.activeIds, [ids[1]]);
    expect(find.text('Running'), findsOneWidget);

    await tester.tap(find.text('Start all'));
    await tester.pumpAndSettle();
    expect(pool.activeIds.toSet(), ids.toSet());
    expect(pool.starts, 2, reason: 'the running one is left alone');

    await tester.tap(find.bySemanticsLabel('Port 12001'));
    await tester.pumpAndSettle();
    expect(pool.activeIds, [ids[0]]);

    await tester.tap(find.text('Stop all'));
    await tester.pumpAndSettle();
    expect(pool.activeIds, isEmpty);
    expect(tester.takeException(), isNull);
  });

  test('ports that are not free are refused', () async {
    await state.addSocksProxies([12000], state.socksServers);
    final id = state.socksProxies.single.id;
    expect(state.socksPortProblem(null), isNotNull);
    expect(state.socksPortProblem(80), isNotNull);
    expect(state.socksPortProblem(70000), isNotNull);
    expect(state.socksPortProblem(Storage.I.socksPort), isNotNull);
    expect(state.socksPortProblem(Storage.I.httpPort), isNotNull);
    expect(state.socksPortProblem(19090), isNotNull);
    expect(state.socksPortProblem(12000), isNotNull);
    expect(state.socksPortProblem(12000, id: id), isNull);
    expect(state.socksPortProblem(12001), isNull);
  });

  test('a change restarts a running port and leaves a stopped one stopped',
      () async {
    await state.addSocksProxies([12000, 12001], state.socksServers);
    final [a, b] = state.socksProxies.map((p) => p.id).toList();
    await state.startSocksProxy(a);
    await state.updateSocksProxy(a, port: 12050, server: state.socksServers[2]);
    expect(pool.running[a]!.$1.port, 12050);
    expect(pool.running[a]!.$2.name, 'Tehran');
    await state.updateSocksProxy(b, port: 12051);
    expect(pool.activeIds, [a]);
    expect(state.socksProxies.map((p) => p.port), [12050, 12051]);
  });

  testWidgets('ads are switched for one port or all of them', (tester) async {
    await state.addSocksProxies([12000, 12001], state.socksServers);
    final [a, b] = state.socksProxies.map((p) => p.id).toList();
    await state.startSocksProxy(a);
    await pump(tester);

    await tester.tap(find.text('Ads allowed').first);
    await tester.pumpAndSettle();
    expect(state.socksProxies.map((p) => p.blockAds), [true, false]);
    expect(pool.starts, 2, reason: 'the running port picks it up at once');

    await tester.tap(find.byType(VeilSwitch).first);
    await tester.pumpAndSettle();
    expect(find.text('Ads blocked'), findsNWidgets(2));
    expect(pool.starts, 2, reason: 'nothing changed for the running one');
    expect(pool.activeIds, [a], reason: 'a stopped port stays stopped');

    await tester.tap(find.byType(VeilSwitch).first);
    await tester.pumpAndSettle();
    expect(state.socksProxies.any((p) => p.blockAds), isFalse);
    expect(Storage.I.blockAds, isFalse, reason: 'not the main setting');
    expect(b, isNotEmpty);
    expect(tester.takeException(), isNull);
  });

  test('a guard change reaches the running ports', () async {
    await state.addSocksProxies([12000, 12001], state.socksServers);
    await state.startSocksProxy(state.socksProxies.first.id);
    await state.setGuard(quic: true);
    expect(pool.starts, 2);
    await state.setGuard(timezone: false);
    expect(pool.starts, 2);
  });

  test('signing out stops the ports of that account', () async {
    await state.addSocksProxies([12000], state.socksServers);
    final id = state.socksProxies.single.id;
    await state.startSocksProxy(id);
    await state.removeSources(state.sources.sources.map((s) => s.id).toList());
    expect(pool.activeIds, isEmpty);
    expect(pool.errors[id], isNotNull);
    await state.startSocksProxy(id);
    expect(pool.activeIds, isEmpty);
  });

  test('without ports the VPN config is what it always was', () async {
    expect(state.engineOptions.coresBeside, isFalse);
    await state.addSocksProxies([12000], state.socksServers);
    expect(state.engineOptions.coresBeside, isTrue);

    Map<String, dynamic> build(TunnelMode mode, String? core) =>
        SingBoxConfigBuilder(
          mode: mode, socksPort: 1, httpPort: 2, dnsServers: const [],
          bypassLan: true, blockAds: false,
          splitMode: SplitMode.exceptListed, splitApps: const ['a.exe'],
          appRoutes: [
            AppRoute(processes: const ['b.exe'], server: state.servers.last)
          ],
          corePath: core,
        ).build(state.servers.first);
    final plain = build(TunnelMode.vpn, null);
    final beside = build(TunnelMode.vpn, r'C:\x\sing-box.exe');
    final rules = (beside['route'] as Map)['rules'] as List;
    expect(rules.removeAt(2), {
      'process_path': [r'C:\x\sing-box.exe'],
      'outbound': 'direct',
    });
    expect(beside, plain);
    expect(build(TunnelMode.proxy, 'x'), build(TunnelMode.proxy, null));
  });
}
