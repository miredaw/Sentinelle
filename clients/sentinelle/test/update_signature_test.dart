import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veil_client/services/storage.dart';
import 'package:veil_client/services/update_service.dart';
import 'package:veil_client/services/update_signature.dart';
import 'package:veil_client/state/app_state.dart';

import 'support/fake_engine.dart';

// Made with the real key by tool/sign_update.py, for a version that will never
// exist.
const _version = '9.9.9.99';
const _sha = '6ce765c53e97f87ed2607ed3604a36bdc9b40d83ce1b642f46659be869c0c5bc';
const _sig =
    'OgAmoWFLtROXg1yo__2wx7x3moQD_LmylWwt7pMfiamoRc-R0FCsfOdTpVEMxM06os0Px1cm7_eRfsH7VkSCw5ytWMIlOkGzEEEUrvgl_4pCSxRzauHIFZNOjWIqOfN-y3FvcZIqSEBMXyACap-0lgPJ6K3bjjSkASUW3xHgPOEHxrWd0gtu1j2ekN9-C-77h0QFCndF0huC9aXfCQ_Jy_9cuAhtnHjRvcMCXlfwFfbj1hmzxFGdfYIGuF59N6OakRuH-TMjNSe7uMHmucqRSighTzXx80ngKy1Ux_ey2wyIl6zqv1C5SzFPTTUR0Jd3awAxYC91zo0uOLpGyDaoSgvv5HXyQwx7m-zsTCxr_H_Vv1UmV3eBDLwgWSj39eH81BewE5szCJUttqWboKQ4SddYzcpSMVwSJ10U_C3l0D_sC32XIN-8GjWpBbc_Yyf5kEsmMBr8F3jIlZ-wRGRX_jxXv7JDNDLAupk6FTNp8M3z1s3XbAJAulvrJA3jW0w8';

UpdateInfo _read({
  String version = _version,
  String sha = _sha,
  String sig = _sig,
  String platform = 'windows',
  bool https = false,
}) =>
    UpdateService.read({
      'latest': version,
      'url': 'https://vault.example/t/abc${sig.isEmpty ? '' : '#s=$sig'}',
      'sha256': sha,
      'mandatory': true,
    }, current: '1.8.1+21', platform: platform, overHttps: https);

bool _onWindows(UpdateInfo i) =>
    i.safeToInstall(isAndroid: false, isWindows: true);

class _Paths extends PathProviderPlatform {
  _Paths(this.dir);
  final String dir;
  @override
  Future<String?> getApplicationSupportPath() async => dir;
}

void main() {
  group('signature', () {
    test('a signed release may be installed over plain http', () {
      final i = _read();
      expect(i.signed, isTrue);
      expect(_onWindows(i), isTrue);
      expect(i.url, 'https://vault.example/t/abc', reason: 'link is clean');
    });

    test('nothing in it can be changed', () {
      for (final i in [
        _read(version: '9.9.9.100'),
        _read(sha: _sha.replaceRange(0, 1, _sha[0] == '0' ? '1' : '0')),
        _read(platform: 'linux'),
        _read(sig: _sig.replaceRange(9, 10, _sig[9] == 'A' ? 'B' : 'A')),
        _read(sig: _sig.substring(4)),
        _read(sig: 'AAAA'),
        _read(sig: '***'),
        _read(sha: ''),
      ]) {
        expect(i.signed, isFalse);
        expect(_onWindows(i), isFalse);
      }
    });

    test('a signature that does not fit is refused over https too', () {
      expect(_onWindows(_read(version: '9.9.9.100', https: true)), isFalse);
    });

    test('unsigned: https as before, http not', () {
      expect(_onWindows(_read(sig: '', https: true)), isTrue);
      expect(_onWindows(_read(sig: '')), isFalse);
      expect(_onWindows(_read(sig: '', sha: '', https: true)), isFalse);
    });

    test('numbers that would trip the arithmetic are refused', () {
      final n = UpdateSignature.publisher;
      expect(n.bitLength, 3072);
      String enc(BigInt v) {
        final h = v.toRadixString(16).padLeft(768, '0');
        return base64Url.encode([
          for (var i = 0; i < 768; i += 2)
            int.parse(h.substring(i, i + 2), radix: 16)
        ]);
      }

      for (final v in [BigInt.zero, BigInt.one, n - BigInt.one, n]) {
        expect(
            UpdateSignature.valid(enc(v),
                platform: 'windows', version: _version, sha256: _sha),
            isFalse);
      }
    });
  });

  group('background download', () {
    late Directory dir;
    late HttpServer site;
    late AppState state;
    late List<int> body;
    var hits = 0;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('upd');
      PathProviderPlatform.instance = _Paths(dir.path);
      Storage.resetForTests();
      SharedPreferences.setMockInitialValues({});
      await Storage.init();
      body = List.generate(300000, (i) => i % 251);
      hits = 0;
      site = await HttpServer.bind('127.0.0.1', 0);
      site.listen((r) async {
        hits++;
        r.response.contentLength = body.length;
        r.response.add(body);
        await r.response.close();
      });
      state = AppState(engine: FakeVpnEngine());
    });
    tearDown(() async {
      state.dispose();
      await site.close(force: true);
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });

    UpdateInfo published({String? sha}) => UpdateInfo(
          available: true,
          latest: '9.9.9.99',
          current: '1.8.1+21',
          url: 'http://127.0.0.1:${site.port}/t/abc',
          notes: '',
          mandatory: true,
          sha256: sha ?? sha256.convert(body).toString(),
          trustedSource: true,
        );
    File at(String name) => File('${dir.path}/updates/$name');

    test('fetches once, keeps it for the next launch, clears old ones',
        () async {
      await Directory('${dir.path}/updates').create();
      await at('sentinelle-1.7.6.16.exe').writeAsString('old');
      await at('notes.txt').writeAsString('not ours');
      state.update = published();
      await state.prepareUpdate();
      expect(state.updateReady, isTrue);
      expect(state.updateProgress, isNull);
      expect(await at('sentinelle-9.9.9.99.exe').length(), body.length);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(at('sentinelle-1.7.6.16.exe').existsSync(), isFalse);
      expect(at('notes.txt').existsSync(), isTrue);
      await state.prepareUpdate();
      expect(hits, 1);

      final next = AppState(engine: FakeVpnEngine())..update = published();
      await next.prepareUpdate();
      expect(next.updateReady, isTrue);
      expect(hits, 1, reason: 'already here');
      next.dispose();
    }, skip: !Platform.isWindows);

    test('a file that is not the published one is never ready, and it stops '
        'asking', () async {
      state.update = published(sha: '0' * 64);
      for (var i = 0; i < 6; i++) {
        await state.prepareUpdate();
      }
      expect(state.updateReady, isFalse);
      expect(state.updateError, isNull);
      expect(hits, 3);
      expect(Directory('${dir.path}/updates').listSync(), isEmpty);
    }, skip: !Platform.isWindows);

    test('off means off', () async {
      state.update = published();
      await state.setAutoUpdate(false);
      await state.prepareUpdate();
      expect(hits, 0);
    }, skip: !Platform.isWindows);

    test('a file changed after the download is not started', () async {
      state.update = published();
      await state.prepareUpdate();
      await at('sentinelle-9.9.9.99.exe').writeAsString('something else');
      expect(await state.installUpdate(), isFalse);
      expect(state.updateError, contains('not the one'));
      expect(state.updateReady, isFalse);
    }, skip: !Platform.isWindows);
  });
}
