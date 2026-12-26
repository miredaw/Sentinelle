import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// Encrypts the few values worth stealing — passwords, session tokens, server
/// credentials — before they reach the preferences file.
///
///  * Windows: DPAPI, bound to the signed-in Windows account.
///  * Android: AES-GCM under a key held by the Android Keystore
///    (`SecretBox.kt`), so a copied data folder is useless elsewhere.
///  * Linux and macOS: no key store that is there on every machine, so the
///    values stay readable to the user — and [lockDown] makes sure it is *only*
///    that user.
///
/// Sealing never fails loudly: a phone with a broken keystore should lose the
/// extra protection, not the ability to stay signed in.
class SecretBox {
  static const _prefix = 'enc1:';
  static const _channel = MethodChannel('app.veil/secrets');

  static bool isSealed(String v) => v.startsWith(_prefix);

  static Future<String> seal(String plain) async {
    try {
      if (Platform.isWindows) {
        final out = _dpapi(utf8.encode(plain), protect: true);
        if (out != null) return '$_prefix${base64.encode(out)}';
      } else if (Platform.isAndroid) {
        final out = await _channel.invokeMethod<String>('seal', plain);
        if (out != null && out.isNotEmpty) return '$_prefix$out';
      }
    } catch (_) {
      // Fall through to storing it as it was always stored.
    }
    return plain;
  }

  /// Null when the value cannot be read back: another Windows account, a
  /// restored phone, a damaged file. The user signs in again.
  static Future<String?> open(String stored) async {
    if (!isSealed(stored)) return stored;
    final body = stored.substring(_prefix.length);
    try {
      if (Platform.isWindows) {
        final out = _dpapi(base64.decode(body), protect: false);
        return out == null ? null : utf8.decode(out);
      }
      if (Platform.isAndroid) {
        return await _channel.invokeMethod<String>('open', body);
      }
    } catch (_) {}
    return null;
  }

  /// Keeps other accounts on the same machine out of the app's folder.
  static Future<void> lockDown() async {
    if (!Platform.isLinux && !Platform.isMacOS) return;
    try {
      final dir = await getApplicationSupportDirectory();
      await Process.run('chmod', ['700', dir.path]);
    } catch (_) {}
  }

  static Uint8List? _dpapi(List<int> data, {required bool protect}) {
    final arena = Arena();
    try {
      final crypt = DynamicLibrary.open('crypt32.dll');
      final free = DynamicLibrary.open('kernel32.dll').lookupFunction<
          Pointer<Void> Function(Pointer<Void>),
          Pointer<Void> Function(Pointer<Void>)>('LocalFree');
      final call = crypt.lookupFunction<_CryptNative, _CryptDart>(
          protect ? 'CryptProtectData' : 'CryptUnprotectData');

      final input = arena<_DataBlob>();
      final bytes = arena<Uint8>(data.isEmpty ? 1 : data.length);
      bytes.asTypedList(data.isEmpty ? 1 : data.length).setAll(0, data);
      input.ref.cbData = data.length;
      input.ref.pbData = bytes;
      final output = arena<_DataBlob>();

      // CRYPTPROTECT_UI_FORBIDDEN: never put a system dialog in the user's way.
      final ok =
          call(input, nullptr, nullptr, nullptr, nullptr, 0x1, output);
      if (ok == 0) return null;
      final result = Uint8List.fromList(
          output.ref.pbData.asTypedList(output.ref.cbData));
      free(output.ref.pbData.cast<Void>());
      return result;
    } finally {
      arena.releaseAll();
    }
  }
}

final class _DataBlob extends Struct {
  @Uint32()
  external int cbData;
  external Pointer<Uint8> pbData;
}

typedef _CryptNative = Int32 Function(Pointer<_DataBlob>, Pointer<Void>,
    Pointer<Void>, Pointer<Void>, Pointer<Void>, Uint32, Pointer<_DataBlob>);
typedef _CryptDart = int Function(Pointer<_DataBlob>, Pointer<Void>,
    Pointer<Void>, Pointer<Void>, Pointer<Void>, int, Pointer<_DataBlob>);
