import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veil_client/services/singbox_config.dart';
import 'package:veil_client/services/storage.dart';
import 'package:veil_client/services/vpn/ad_list.dart';
import 'package:veil_client/state/app_state.dart';

import 'support/fake_engine.dart';
import 'support/servers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the list ships with the app and is unpacked whole', () async {
    final dir = Directory.systemTemp.createTempSync('veil-ads');
    PathProviderPlatform.instance = FakePaths(dir.path);
    final path = await AdList.path();
    final asset = await rootBundle.load(AdList.asset);
    expect(File(path).lengthSync(), asset.lengthInBytes);
    expect(asset.lengthInBytes, greaterThan(1000000));
    dir.deleteSync(recursive: true);
  });

  test('blocks by lookup and by connection, only when asked to', () {
    Map<String, dynamic> build(bool on, String? list) => SingBoxConfigBuilder(
          mode: TunnelMode.vpn, socksPort: 1, httpPort: 2,
          dnsServers: const [], bypassLan: true, blockAds: on, adList: list,
        ).build(ssServer(1, '192.0.2.1', 443));
    final on = build(true, 'ads.srs');
    expect((on['route'] as Map)['rules'],
        contains(equals({'rule_set': 'ads', 'action': 'reject'})));
    expect((on['dns'] as Map)['rules'], hasLength(1));
    for (final off in [build(false, 'ads.srs'), build(true, null)]) {
      expect('$off', isNot(contains('rule_set')));
      expect((off['dns'] as Map).containsKey('rules'), isFalse);
    }
  });

  test('switching it on or off applies to a running connection', () async {
    Storage.resetForTests();
    SharedPreferences.setMockInitialValues({'guard_dns': false,
      'guard_ipv6': false, 'guard_webrtc': false});
    await Storage.init();
    final engine = FakeVpnEngine();
    final state = AppState(engine: engine)..authStage = AuthStage.loggedIn;
    state.seedSource(servers: [ssServer(1, '192.0.2.1', 443)]);
    await state.setBlockAds(true);
    expect(engine.connectCalls, 0);
    await state.connect();
    await Future<void>.delayed(Duration.zero);
    await state.setBlockAds(false);
    expect(engine.connectCalls, 2);
    expect(state.engineOptions.blockAds, isFalse);
    state.dispose();
  });
}
