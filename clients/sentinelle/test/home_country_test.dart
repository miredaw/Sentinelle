import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veil_client/services/source_registry.dart';
import 'package:veil_client/services/storage.dart';
import 'package:veil_client/services/vpn/vpn_engine.dart';
import 'package:veil_client/state/app_state.dart';

import 'support/fake_engine.dart';

void main() {
  test('where the user is comes from outside the tunnel, and is remembered',
      () async {
    Storage.resetForTests();
    SharedPreferences.setMockInitialValues({});
    await Storage.init();
    var country = 'IT';
    final srv = await HttpServer.bind('127.0.0.1', 0);
    addTearDown(() => srv.close(force: true));
    srv.listen((r) async {
      r.response
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({
          'ok': true,
          'token': 't',
          'panel': 'P',
          'profile': {'id': 1, 'name': 'u'},
          'servers': const [],
          'you': {'ip': '93.50.1.2', 'country': country},
        }));
      await r.response.close();
    });
    final reg = SourceRegistry();
    var tunnel = false;
    reg.tunnelled = () => tunnel;
    expect(
        await reg.addAccount('http://127.0.0.1:${srv.port}', 'u', 'p',
            allowPlaintext: true),
        isNull);
    final id = reg.accounts.single.id;
    expect(reg.originOf(id)!.country, 'IT');

    tunnel = true;
    country = 'TR';
    await reg.refreshAll();
    expect(reg.originOf(id)!.country, 'IT', reason: 'that was the exit');

    tunnel = false;
    country = 'FR';
    await reg.refreshAll();
    expect(reg.originOf(id)!.country, 'FR');

    final state = AppState(engine: FakeVpnEngine());
    expect(state.origin.country, 'FR', reason: 'known before any answer');
    expect(state.sources.tunnelled(), isFalse);
    state.vpnState = VpnState.connected;
    expect(state.sources.tunnelled(), isTrue);
    state.dispose();
  });
}
