import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veil_client/services/storage.dart';
import 'package:veil_client/services/update_service.dart';
import 'package:veil_client/state/app_state.dart';
import 'package:veil_client/theme.dart';
import 'package:veil_client/widgets/update_banner.dart';

import 'support/fake_engine.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.dir);
  final String dir;
  @override
  Future<String?> getApplicationSupportPath() async => dir;
}

void main() {
  testWidgets('says what a press will do: link, download, install',
      (tester) async {
    Storage.resetForTests();
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(Storage.init);
    final dir = Directory.systemTemp.createTempSync('ban');
    PathProviderPlatform.instance = _Paths(dir.path);
    final body = utf8.encode('installer');
    final state = AppState(engine: FakeVpnEngine());
    UpdateInfo info(bool https) => UpdateInfo(
          available: true,
          latest: '9.9.9.99',
          current: '1.8.1+21',
          url: 'https://vault.example/t/abc',
          notes: '',
          mandatory: true,
          sha256: sha256.convert(body).toString(),
          trustedSource: https,
        );
    Future<void> show() async {
      await tester.pumpWidget(MaterialApp(
        theme: buildVeilTheme(),
        home: Scaffold(
          body: ListenableBuilder(
            listenable: state,
            builder: (_, _) =>
                SizedBox(width: 400, child: UpdateBanner(state: state)),
          ),
        ),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);
    }

    state.update = info(false);
    await show();
    expect(find.text('Open download page'), findsOneWidget);

    state.update = info(true);
    await show();
    expect(find.text('Download & install'), findsOneWidget);

    // Already fetched by an earlier launch.
    Directory('${dir.path}/updates').createSync();
    File('${dir.path}/updates/sentinelle-9.9.9.99.exe').writeAsBytesSync(body);
    await tester.runAsync(state.prepareUpdate);
    await show();
    expect(find.text('Version 9.9.9.99 is ready to install'), findsOneWidget);
    expect(find.text('Install now'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    state.dispose();
    dir.deleteSync(recursive: true);
  }, skip: !Platform.isWindows);
}
