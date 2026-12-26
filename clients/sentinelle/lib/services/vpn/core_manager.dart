import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

enum CoreKind { xray, singbox }

class CoreDownloadException implements Exception {
  CoreDownloadException(this.message, {this.attempts = const []});
  final String message;
  final List<String> attempts;
  @override
  String toString() => message;
}

/// Finds, downloads and version-checks the proxy cores the desktop app runs.
///
/// Lookup order for both cores:
///   1. explicit path from settings
///   2. next to the app executable (what a bundled build ships)
///   3. the managed copy in the app-support directory
///   4. on PATH
class CoreManager {
  static String exeName(CoreKind kind) {
    final base = kind == CoreKind.xray ? 'xray' : 'sing-box';
    return Platform.isWindows ? '$base.exe' : base;
  }

  static String label(CoreKind kind) =>
      kind == CoreKind.xray ? 'Xray' : 'sing-box';

  /// The one version of each core the app will fetch.
  ///
  /// Pinned rather than "latest", because the hashes below are what make a
  /// download from a third-party mirror safe to run, and a hash can only be
  /// known for a version that existed when this build was made. It is also the
  /// version the generated configuration was tested against.
  static const _pinned = {
    CoreKind.xray: '25.3.6',
    CoreKind.singbox: '1.13.18',
  };

  /// SHA-256 of every archive the app may download, from the projects' own
  /// GitHub releases. Update together with [_pinned].
  ///
  /// The core runs with the app's rights — as administrator in VPN mode — and
  /// three of the four download sources are mirrors run by strangers. An
  /// archive that is not listed here is never unpacked.
  static const _sha256 = <String, String>{
    'sing-box-1.13.18-windows-amd64.zip':
        '65045155ffdc506334f01a4353889657ddfc024f72b394081a9abaef34dfbef3',
    'sing-box-1.13.18-windows-arm64.zip':
        '7b3bed93f5e41ee6715db30f58283ec1de9a616f671e4dc1d70832242ce1c474',
    'sing-box-1.13.18-linux-amd64.tar.gz':
        'd34d987ed6ae39ca3760269264fb502b867e5477db45518c829b07776245c495',
    'sing-box-1.13.18-linux-arm64.tar.gz':
        'a894f6152cade4a2c9d062762d54dea0c1aee673ab4759e0829e19cace932719',
    'sing-box-1.13.18-darwin-amd64.tar.gz':
        '500f0decfc21f7cdb2aaa4fe193b7857a41b07c38ee3a0b15bd53e3c7af3671c',
    'sing-box-1.13.18-darwin-arm64.tar.gz':
        '9fbc05946b584423457a2778035e0cee2d9b239a4af5ae1932d9b79991149107',
  };

  static String pinnedVersion(CoreKind kind) => _pinned[kind]!;

  /// Throws unless [bytes] is exactly the archive the project published.
  @visibleForTesting
  static void verifyArchive(String asset, List<int> bytes) {
    final expected = _sha256[asset];
    if (expected == null) {
      throw 'no known checksum for $asset, so it was not installed';
    }
    if (sha256.convert(bytes).toString() != expected) {
      throw 'checksum mismatch — the file was altered or damaged and was '
          'not installed';
    }
  }

  static Future<Directory> coreDir() async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}${Platform.pathSeparator}core');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  static Future<String?> resolve(CoreKind kind, String explicitPath) async {
    final name = exeName(kind);

    if (explicitPath.trim().isNotEmpty && await File(explicitPath).exists()) {
      return explicitPath;
    }
    final beside = _besideExecutable(name);
    if (beside != null && await File(beside).exists()) return beside;

    final managed = '${(await coreDir()).path}${Platform.pathSeparator}$name';
    if (await File(managed).exists()) return managed;

    return _onPath(name);
  }

  static String? _besideExecutable(String name) {
    try {
      final exeDir = File(Platform.resolvedExecutable).parent.path;
      return '$exeDir${Platform.pathSeparator}$name';
    } catch (_) {
      return null;
    }
  }

  static Future<String?> _onPath(String name) async {
    try {
      final r = await Process.run(Platform.isWindows ? 'where' : 'which', [name]);
      if (r.exitCode == 0) {
        final line = (r.stdout as String).split('\n').first.trim();
        if (line.isNotEmpty && await File(line).exists()) return line;
      }
    } catch (_) {}
    return null;
  }

  /// Cached: it shells out on POSIX, and the answer cannot change under us.
  static String? _archCache;

  static String _arch() => _archCache ??= _detectArch();

  static String _detectArch() {
    if (Platform.isWindows) {
      // ARCHITEW6432 is what a 32-bit process on a 64-bit machine sees;
      // PROCESSOR_ARCHITECTURE on its own would call that machine x86.
      final env = [
        Platform.environment['PROCESSOR_ARCHITEW6432'] ?? '',
        Platform.environment['PROCESSOR_ARCHITECTURE'] ?? '',
      ].join(' ').toLowerCase();
      return env.contains('arm64') ? 'arm64' : 'amd64';
    }
    // `uname -m` rather than the Dart SDK's own architecture, because it is the
    // one answer that stays right under Rosetta: a translated process reports
    // x86_64 and must be handed an x86_64 core, not the arm64 one the machine
    // could otherwise run.
    try {
      final r = Process.runSync('uname', ['-m']);
      switch ((r.stdout as String).trim().toLowerCase()) {
        case 'arm64':
        case 'aarch64':
          return 'arm64';
        case 'x86_64':
        case 'amd64':
          return 'amd64';
      }
    } catch (_) {
      // Fall through to the SDK's own idea of the architecture.
    }
    return Platform.version.toLowerCase().contains('arm64') ? 'arm64' : 'amd64';
  }

  static String _os() {
    if (Platform.isWindows) return 'windows';
    if (Platform.isMacOS) return 'macos';
    return 'linux';
  }

  /// Release asset name for this machine.
  ///
  /// [os] and [arch] are injectable so the naming can be tested for every
  /// platform from any of them.
  static String assetName(
    CoreKind kind,
    String version, {
    String? os,
    String? arch,
  }) {
    final o = os ?? _os();
    final a = arch ?? _arch();
    if (kind == CoreKind.xray) {
      const map = {
        'windows-amd64': 'Xray-windows-64.zip',
        'windows-arm64': 'Xray-windows-arm64-v8a.zip',
        'macos-amd64': 'Xray-macos-64.zip',
        'macos-arm64': 'Xray-macos-arm64-v8a.zip',
        'linux-amd64': 'Xray-linux-64.zip',
        'linux-arm64': 'Xray-linux-arm64-v8a.zip',
      };
      return map['$o-$a'] ?? 'Xray-linux-64.zip';
    }
    // The two projects disagree about what macOS is called: Xray publishes
    // `Xray-macos-…`, sing-box publishes `sing-box-…-darwin-…`. Asking sing-box
    // for "macos" is a 404 down every mirror, which is why the macOS build
    // could never install a core.
    final platform = o == 'macos' ? 'darwin' : o;
    // Windows is the only .zip; darwin and linux are both .tar.gz.
    final ext = platform == 'windows' ? 'zip' : 'tar.gz';
    return 'sing-box-$version-$platform-$a.$ext';
  }

  static String _repo(CoreKind kind) =>
      kind == CoreKind.xray ? 'XTLS/Xray-core' : 'SagerNet/sing-box';

  /// Candidate URLs, in order. Direct GitHub first, then mirrors that are
  /// commonly reachable where GitHub is not.
  static List<String> _urls(CoreKind kind, String version, String asset) {
    final tag = kind == CoreKind.xray ? 'v$version' : 'v$version';
    final direct =
        'https://github.com/${_repo(kind)}/releases/download/$tag/$asset';
    return [
      direct,
      'https://ghfast.top/$direct',
      'https://gh-proxy.com/$direct',
      'https://ghproxy.net/$direct',
    ];
  }

  /// Downloads the core into the managed directory, trying each mirror.
  /// Reports 0..1 progress plus a human-readable note.
  static Future<String> download(
    CoreKind kind, {
    void Function(double progress, String note)? onProgress,
  }) async {
    final version = _pinned[kind]!;
    final asset = assetName(kind, version);
    final urls = _urls(kind, version, asset);

    final attempts = <String>[];
    for (var i = 0; i < urls.length; i++) {
      final url = urls[i];
      final host = Uri.parse(url).host;
      try {
        onProgress?.call(0.05, 'Downloading ${label(kind)} $version from $host…');
        final bytes = await _fetch(url, (p) {
          onProgress?.call(0.05 + 0.80 * p,
              'Downloading ${label(kind)} $version from $host…');
        });
        onProgress?.call(0.86, 'Verifying…');
        verifyArchive(asset, bytes);
        onProgress?.call(0.88, 'Extracting…');
        final path = await _extract(kind, asset, bytes);
        onProgress?.call(1, '${label(kind)} $version installed');
        return path;
      } catch (e) {
        attempts.add('$host — $e');
      }
    }

    throw CoreDownloadException(
      'Could not download ${label(kind)} $version. GitHub and all mirrors '
      'failed. You can install it manually instead: download $asset, unzip it, '
      'and point Settings → Custom core path at the ${exeName(kind)} file.',
      attempts: attempts,
    );
  }

  static Future<List<int>> _fetch(
      String url, void Function(double) onProgress) async {
    final client = http.Client();
    try {
      final req = http.Request('GET', Uri.parse(url))
        ..headers['User-Agent'] = 'VeilClient'
        ..followRedirects = true;
      final resp = await client.send(req).timeout(const Duration(seconds: 45));
      if (resp.statusCode != 200) {
        throw 'HTTP ${resp.statusCode}';
      }
      final total = resp.contentLength ?? 0;
      final bytes = <int>[];
      await for (final chunk in resp.stream.timeout(const Duration(seconds: 60))) {
        bytes.addAll(chunk);
        if (total > 0) onProgress(bytes.length / total);
      }
      if (bytes.length < 1024) throw 'response too small (${bytes.length} bytes)';
      return bytes;
    } finally {
      client.close();
    }
  }

  /// Everything we keep out of a release archive.
  static bool _wanted(CoreKind kind, String fileName) {
    final want = <String>{
      exeName(kind),
      if (kind == CoreKind.xray) ...['geoip.dat', 'geosite.dat'],
      if (kind == CoreKind.singbox && Platform.isWindows) 'libcronet.dll',
      if (kind == CoreKind.singbox && Platform.isLinux) 'libcronet.so',
      if (kind == CoreKind.singbox && Platform.isMacOS) 'libcronet.dylib',
    };
    return want.contains(fileName);
  }

  static Future<String> _extract(
      CoreKind kind, String assetName, List<int> bytes) async {
    final dir = await coreDir();
    final Archive archive;
    if (assetName.endsWith('.tar.gz')) {
      archive = TarDecoder().decodeBytes(GZipDecoder().decodeBytes(bytes));
    } else {
      archive = ZipDecoder().decodeBytes(bytes);
    }

    String? exePath;
    for (final f in archive) {
      if (!f.isFile) continue;
      final name = f.name.split('/').last.split('\\').last;
      if (!_wanted(kind, name)) continue;
      final out = File('${dir.path}${Platform.pathSeparator}$name');
      await out.writeAsBytes(f.readBytes() ?? const <int>[], flush: true);
      if (name == exeName(kind)) exePath = out.path;
    }

    if (exePath == null) {
      throw 'archive did not contain ${exeName(kind)}';
    }
    if (!Platform.isWindows) {
      await Process.run('chmod', ['+x', exePath]);
    }
    return exePath;
  }

  static Future<String> version(String corePath) async {
    try {
      final r = await Process.run(corePath, ['version'])
          .timeout(const Duration(seconds: 8));
      final first = (r.stdout as String)
          .split('\n')
          .map((s) => s.trim())
          .firstWhere((s) => s.isNotEmpty, orElse: () => '');
      return first;
    } catch (_) {
      return '';
    }
  }

  /// Copies a user-picked binary into the managed directory so the app owns a
  /// stable path even if the original is moved.
  static Future<String> adoptBinary(CoreKind kind, String sourcePath) async {
    final src = File(sourcePath);
    if (!await src.exists()) throw 'File not found: $sourcePath';
    final dir = await coreDir();
    final dest = File('${dir.path}${Platform.pathSeparator}${exeName(kind)}');
    await src.copy(dest.path);
    if (!Platform.isWindows) {
      await Process.run('chmod', ['+x', dest.path]);
    }
    return dest.path;
  }
}
