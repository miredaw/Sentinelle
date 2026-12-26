import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Checks that a release really comes from whoever makes this app.
///
/// Most apps reach their panel over plain http, where anybody on the way can
/// rewrite the answer: the version, the link and the hash alike. A signature
/// made with a key that never leaves the publisher cannot be rewritten, so it
/// is what makes an update safe to start there. See `tool/sign_update.py`.
class UpdateSignature {
  /// Public half of the publisher's key: RSA, 3072 bits, exponent 65537.
  static final publisher = BigInt.parse(
      'c8713f8917078c17e2673b676921e4febc80bbb86d5493ed83e72bcc2fd25400'
      'f8148a1d0432a3271d448c2bd73c53ea215b47aaebf71c7e494d9cb181debf5e'
      'cb5da95727cdfe03a223028d01378705a741d2720415c9a4e2684a7cf2fc5cd6'
      '6365354f747e757bac84ef9fe04d17041d16e91e5106995223add08793ec1ead'
      '9782f33f1518fcac16164324f530e2fb086a0a0ed8f71b70e780edb4fc5597f8'
      '9ece4878c514ceae50f315866421952c7441e9262bd73559d72b68ba681fd0f8'
      'afcc0fe88e0fc83b89e0e2cb1620052f56cd2130645ca82ed8a8b6e131230cd8'
      '8c800272f74e56abbf323747ebdafb6fec275484719db0545eb86d08c7de4843'
      '2085601bbb580d9157cba1336e0511db7ac407e6350825d4fb698e5b22c0236f'
      'd27b229837fc854c180c7d30553fc5cac865e5cbc50416bc3b26ea8fe4179d5e'
      'd8ee033203cd7fa1088d090046a37af0222ee1c423cb92071edafd790698f5c8'
      '5a2e56598fccbccc121329f78030e862bde49f807eece86b3c30c364ca213deb',
      radix: 16);
  static final _exponent = BigInt.from(65537);

  /// The signature in a published link, after the '#', or '' without one.
  static String of(Uri? url) {
    final f = url?.fragment ?? '';
    return f.startsWith('s=') ? f.substring(2) : '';
  }

  static String message(String platform, String version, String sha256) =>
      'sentinelle-update-v1\n$platform\n$version\n$sha256\n';

  /// True when [signature], in base64url, was made for exactly this release.
  static bool valid(
    String signature, {
    required String platform,
    required String version,
    required String sha256,
    BigInt? key,
  }) {
    if (signature.isEmpty || sha256.isEmpty) return false;
    // A line break inside a field would let one release read as another.
    if (version.contains('\n') || platform.contains('\n')) return false;
    final n = key ?? publisher;
    final size = (n.bitLength + 7) ~/ 8;
    final Uint8List raw;
    try {
      raw = base64Url.decode(base64Url.normalize(signature));
    } on FormatException {
      return false;
    }
    if (raw.length != size) return false;
    final s = _number(raw);
    if (s >= n) return false;

    // PKCS #1 v1.5. The whole block is built here and compared, rather than
    // the other one taken apart: there is then nothing to be fooled about.
    final digest = _sha256(utf8.encode(message(platform, version, sha256)));
    final tail = [..._sha256Header, ...digest];
    final want = Uint8List(size)
      ..fillRange(0, size, 0xff)
      ..[0] = 0
      ..[1] = 1
      ..[size - tail.length - 1] = 0
      ..setAll(size - tail.length, tail);
    return s.modPow(_exponent, n) == _number(want);
  }

  static const _sha256Header = [
    0x30, 0x31, 0x30, 0x0d, 0x06, 0x09, 0x60, 0x86, 0x48, 0x01, //
    0x65, 0x03, 0x04, 0x02, 0x01, 0x05, 0x00, 0x04, 0x20,
  ];

  static List<int> _sha256(List<int> bytes) => sha256Hash.convert(bytes).bytes;

  static BigInt _number(List<int> bytes) => BigInt.parse(
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join(),
      radix: 16);
}

/// Named apart from the `sha256` parameters above.
const sha256Hash = sha256;
