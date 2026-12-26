// One group per way the app used to trust something it had no reason to, or
// claim something it had not checked.

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veil_client/branding.dart';
import 'package:veil_client/models/sources.dart';
import 'package:veil_client/services/api.dart';
import 'package:veil_client/services/routing.dart';
import 'package:veil_client/services/secret_box.dart';
import 'package:veil_client/services/singbox_config.dart';
import 'package:veil_client/services/source_registry.dart';
import 'package:veil_client/services/storage.dart';
import 'package:veil_client/services/update_service.dart';
import 'package:veil_client/services/vpn/android_engine.dart';
import 'package:veil_client/services/vpn/core_manager.dart';
import 'package:veil_client/services/vpn/leak_guard.dart';

class _Paths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _Paths(this.dir);
  final String dir;
  @override
  Future<String?> getApplicationSupportPath() async => dir;
}

void main() {
  late Directory tmp;
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('veil-hard');
    PathProviderPlatform.instance = _Paths(tmp.path);
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  group('updates', () {
    UpdateInfo info({String hash = '', bool https = true, String url = 'https://x/y'}) =>
        UpdateInfo(
          available: true,
          latest: '9.9.9',
          current: '1.0.0',
          url: url,
          notes: '',
          mandatory: false,
          sha256: hash,
          trustedSource: https,
        );
    final good = 'a' * 64;

    test('Windows starts only what the panel vouched for over https', () {
      bool ok(UpdateInfo i) => i.safeToInstall(isAndroid: false, isWindows: true);
      expect(ok(info(hash: good)), isTrue);
      expect(ok(info()), isFalse);
      expect(ok(info(hash: good, https: false)), isFalse);
    });

    test('Android checks the signature itself, so a hash is optional', () {
      expect(info().safeToInstall(isAndroid: true, isWindows: false), isTrue);
    });

    test('only a real SHA-256 counts as one', () {
      expect(UpdateService.normaliseHash(' ${'A' * 64} '), good);
      expect(UpdateService.normaliseHash('abc'), '');
      expect(UpdateService.normaliseHash(null), '');
      expect(UpdateService.normaliseHash(5), '');
    });

    test('a swapped file is refused and deleted; the right one is kept',
        () async {
      final body = utf8.encode('installer ' * 500);
      final srv = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      srv.listen((r) async {
        r.response.add(body);
        await r.response.close();
      });
      addTearDown(() => srv.close(force: true));
      final url = 'http://127.0.0.1:${srv.port}/t/token';

      await expectLater(
        UpdateService.download(info(hash: 'b' * 64, url: url)),
        throwsA(isA<UpdateDownloadException>()),
      );
      final dir = Directory('${tmp.path}${Platform.pathSeparator}updates');
      expect(dir.listSync(), isEmpty);

      final file = await UpdateService.download(
          info(hash: sha256.convert(body).toString(), url: url));
      expect(await file.readAsBytes(), body);
    });
  });

  group('core downloads', () {
    test('an altered archive is refused', () {
      expect(
        () => CoreManager.verifyArchive(
            'sing-box-1.13.18-windows-amd64.zip', List.filled(4096, 1)),
        throwsA(contains('checksum mismatch')),
      );
    });

    test('an archive nobody published a hash for is refused', () {
      expect(
        () => CoreManager.verifyArchive('sing-box-9.9.9-linux-amd64.tar.gz', []),
        throwsA(contains('no known checksum')),
      );
    });

    test('every platform the app can ask for has a hash', () {
      final v = CoreManager.pinnedVersion(CoreKind.singbox);
      for (final os in const ['windows', 'linux', 'macos']) {
        for (final arch in const ['amd64', 'arm64']) {
          final asset =
              CoreManager.assetName(CoreKind.singbox, v, os: os, arch: arch);
          expect(() => CoreManager.verifyArchive(asset, []),
              throwsA(contains('mismatch')),
              reason: asset);
        }
      }
    });
  });

  group('plain http panels', () {
    test('what counts as unencrypted', () {
      expect(PanelApi.isPlaintext('http://1.2.3.4:5000'), isTrue);
      expect(PanelApi.isPlaintext('HTTP://panel.example.com'), isTrue);
      expect(PanelApi.isPlaintext('https://1.2.3.4:5000'), isFalse);
      expect(PanelApi.isPlaintext('http://127.0.0.1:5000'), isFalse);
      expect(PanelApi.isPlaintext('http://127.evil.example'), isTrue);
    });

    test('no password is sent until the user agrees', () async {
      if (kRequireHttps) return;
      final ips = [
        for (final i in await NetworkInterface.list(
            type: InternetAddressType.IPv4))
          ...i.addresses
      ].where((a) => !a.isLoopback).toList();
      if (ips.isEmpty) return;
      final seen = <String>[];
      final srv = await HttpServer.bind(ips.first, 0);
      srv.listen((r) async {
        seen.add('${r.method} ${r.uri.path}');
        r.response
          ..headers.contentType = ContentType.json
          ..statusCode = r.uri.path.endsWith('ping') ? 200 : 401
          ..write(jsonEncode({'ok': true, 'panel': 'P', 'error': 'no'}));
        await r.response.close();
      });
      addTearDown(() => srv.close(force: true));
      Storage.resetForTests();
      SharedPreferences.setMockInitialValues({});
      await Storage.init();

      final reg = SourceRegistry();
      final address = '${ips.first.address}:${srv.port}';
      expect(await reg.addAccount(address, 'u', 'p'), contains('not sent'));
      expect(reg.plaintextPanel, 'http://$address');
      expect(seen.where((s) => s.startsWith('POST')), isEmpty);

      await reg.addAccount(reg.plaintextPanel!, 'u', 'p', allowPlaintext: true);
      expect(seen, contains('POST /api/client/login'));
      expect(reg.plaintextPanel, isNull);
    });

    test('a redirect from https down to http is not followed', () async {
      final hosts = <String>[];
      final api = PanelApi(
        baseUrl: 'https://panel.example.com',
        httpClient: MockClient((r) async {
          hosts.add(r.url.toString());
          return http.Response('', 302,
              headers: {'location': 'http://evil.example${r.url.path}'});
        }),
      );
      await expectLater(
          api.login('u', 'p'), throwsA(isA<ApiException>()));
      expect(hosts, hasLength(1));
      expect(hosts.single, startsWith('https://'));
    });
  });

  group('stored credentials', () {
    LocationSource source() => LocationSource(
          id: 's1',
          kind: SourceKind.account,
          baseUrl: 'https://p',
          token: 'tok-secret',
          username: 'ann',
          password: 'pass-secret',
        );

    test('survive a restart and are not readable on disk', () async {
      Storage.resetForTests();
      SharedPreferences.setMockInitialValues({});
      await Storage.init();
      await Storage.I.setSources([source()]);
      await Storage.I.setSavedPassword('pass-secret');

      final p = await SharedPreferences.getInstance();
      if (Platform.isWindows) {
        for (final k in const ['location_sources', 'saved_password']) {
          expect(p.getString(k), startsWith('enc1:'));
          expect(p.getString(k), isNot(contains('secret')));
        }
      }
      Storage.resetForTests();
      await Storage.init();
      expect(Storage.I.sources.single.password, 'pass-secret');
      expect(Storage.I.sources.single.token, 'tok-secret');
      expect(Storage.I.savedPassword, 'pass-secret');
    });

    test('an older install keeps its account and gets sealed', () async {
      Storage.resetForTests();
      SharedPreferences.setMockInitialValues({
        'location_sources': jsonEncode([source().toJson()]),
      });
      await Storage.init();
      expect(Storage.I.sources.single.password, 'pass-secret');
      final p = await SharedPreferences.getInstance();
      expect(SecretBox.isSealed(p.getString('location_sources')!),
          Platform.isWindows);
    });

    test('a value that cannot be opened reads as absent', () async {
      Storage.resetForTests();
      SharedPreferences.setMockInitialValues({'auth_token': 'enc1:AAAA'});
      await Storage.init();
      expect(Storage.I.token, isNull);
    });

    test('the last of several quick writes wins', () async {
      Storage.resetForTests();
      SharedPreferences.setMockInitialValues({});
      await Storage.init();
      Storage.I.setToken('one');
      Storage.I.setToken('two');
      await Storage.I.setToken('three');
      Storage.resetForTests();
      await Storage.init();
      expect(Storage.I.token, 'three');
    });
  });

  group('Android split tunnelling', () {
    test('"only selected" lets the selected in', () {
      final s = AndroidVpnEngine.splitLists(
          SplitMode.onlyListed, [' com.a ', '', 'com.b']);
      expect(s.allowed, ['com.a', 'com.b']);
      expect(s.blocked, isNull);
    });
    test('"all except" keeps the selected out', () {
      final s =
          AndroidVpnEngine.splitLists(SplitMode.exceptListed, ['com.a']);
      expect(s.blocked, ['com.a']);
      expect(s.allowed, isNull);
    });
    test('"all", or nothing selected, restricts nothing', () {
      for (final s in [
        AndroidVpnEngine.splitLists(SplitMode.all, ['com.a']),
        AndroidVpnEngine.splitLists(SplitMode.onlyListed, [' ']),
      ]) {
        expect(s.allowed, isNull);
        expect(s.blocked, isNull);
      }
    });
  });

  group('leak probes', () {
    test('are well-formed packets', () {
      final q = LeakGuard.quicProbe(List.filled(8, 7));
      expect(q, hasLength(1200));
      expect(q.sublist(0, 6), [0xC0, 0x1a, 0x2a, 0x3a, 0x4a, 8]);
      expect(LeakGuard.stunProbe(List.filled(12, 1)), hasLength(20));
      final d = LeakGuard.dnsProbe([1, 2]);
      expect(d.sublist(0, 6), [1, 2, 1, 0, 0, 1]);
      expect(d.sublist(12, 24), [10, ...'cloudflare'.codeUnits, 3]);
    });
  });

  test('the block lets out the app, its lookups and nothing else', () {
    final c = const SingBoxConfigBuilder(
      mode: TunnelMode.vpn,
      socksPort: 10808,
      httpPort: 10809,
      dnsServers: ['1.1.1.1', '8.8.8.8'],
      bypassLan: false,
      blockAds: false,
    ).buildBlock(appProcess: 'app.exe', resolvable: ['srv.example']);
    final rules = (c['route'] as Map)['rules'] as List;
    expect(rules.last, {
      'inbound': ['tun-in'],
      'action': 'reject',
    });
    expect(rules.where((r) => (r as Map)['outbound'] == 'direct'), [
      {
        'process_name': ['app.exe'],
        'outbound': 'direct',
      }
    ]);
    expect(((c['dns'] as Map)['rules'] as List).single,
        {'domain': ['srv.example'], 'invert': true, 'action': 'reject'});
  });
}
