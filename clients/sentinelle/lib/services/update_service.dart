import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import '../branding.dart';
import 'api.dart';
import 'update_signature.dart';
import 'vpn/elevation.dart';
import 'vpn/local_proxy.dart';

class UpdateInfo {
  const UpdateInfo({
    required this.available,
    required this.latest,
    required this.current,
    required this.url,
    required this.notes,
    required this.mandatory,
    this.sha256 = '',
    this.trustedSource = false,
    this.signature = '',
    this.signed = false,
  });

  final bool available;
  final String latest;
  final String current;
  final String url;
  final String notes;
  final bool mandatory;

  /// What the panel says the file hashes to, lower-case hex, or '' when it did
  /// not say.
  final String sha256;

  /// True when the panel itself was asked over https. A hash that arrived over
  /// plain http proves nothing: whoever swapped the file swapped the hash too.
  final bool trustedSource;

  /// The publisher's signature that came with the link, or ''.
  final String signature;

  /// True when [signature] was made by the publisher for this very version and
  /// hash. That holds however the answer travelled.
  final bool signed;

  static const none = UpdateInfo(
    available: false,
    latest: '',
    current: '',
    url: '',
    notes: '',
    mandatory: false,
  );

  /// True when the client can fetch and start the new build itself, rather than
  /// handing the user a link and hoping.
  ///
  /// Always false in the Play build — see [kSelfUpdate].
  bool get installable =>
      kSelfUpdate &&
      available &&
      url.isNotEmpty &&
      Uri.tryParse(url)?.hasScheme == true &&
      safeToInstall(isAndroid: Platform.isAndroid, isWindows: Platform.isWindows);

  /// Whether this build may be fetched *and started* by the app.
  ///
  /// Android refuses an APK that is not signed with the installed app's own
  /// key, so there a missing hash costs nothing. Windows starts whatever it is
  /// given, as administrator, so there the hash has to be beyond doubt: signed
  /// by the publisher, or read from the panel over https. Failing that, the
  /// user is shown the link instead.
  @visibleForTesting
  bool safeToInstall({required bool isAndroid, required bool isWindows}) {
    if (isAndroid) return true;
    if (!isWindows || sha256.isEmpty) return false;
    // A signature that does not fit means somebody changed something.
    return signature.isEmpty ? trustedSource : signed;
  }
}

/// Asks the panel whether a newer client build exists for this platform, and
/// fetches it when there is one.
///
/// The panel is the source of truth here rather than a store or GitHub: the
/// people running these panels distribute the apps themselves, often to
/// networks where neither is reachable.
class UpdateService {
  static String get platformKey {
    if (Platform.isAndroid) return 'android';
    if (Platform.isWindows) return 'windows';
    if (Platform.isMacOS) return 'macos';
    return 'linux';
  }

  /// This build's version *including* its build number.
  ///
  /// `PackageInfo.version` alone is what made an up-to-date app keep offering
  /// its own update: a pubspec `1.2.0+3` reports version "1.2.0", so a panel
  /// publishing "1.2.0.3" compared 1.2.0.3 against 1.2.0 and found it newer,
  /// for ever. The build number is part of the version everywhere it is
  /// published, so it has to be part of the version we compare.
  static String versionOf(PackageInfo info) => info.buildNumber.trim().isEmpty
      ? info.version
      : '${info.version}+${info.buildNumber}';

  /// Orders two versions numerically: >0 when [a] is newer, 0 when they match.
  ///
  /// Separators are interchangeable (`1.2.0+3`, `1.2.0.3` and `1.2.0-3` are the
  /// same build) and non-digits are dropped, so `v1.2.0-beta` still compares.
  /// Missing trailing components count as zero, which is what makes `1.2.0`
  /// and `1.2.0+0` equal rather than one being newer than the other.
  static int compareVersions(String a, String b) {
    List<int> parts(String v) => v
        .split(RegExp(r'[.\-+_ ]'))
        .map((chunk) {
          final digits = chunk.replaceAll(RegExp(r'\D'), '');
          return digits.isEmpty ? 0 : (int.tryParse(digits) ?? 0);
        })
        .toList();

    final pa = parts(a);
    final pb = parts(b);
    for (var i = 0; i < (pa.length > pb.length ? pa.length : pb.length); i++) {
      final x = i < pa.length ? pa[i] : 0;
      final y = i < pb.length ? pb[i] : 0;
      if (x != y) return x > y ? 1 : -1;
    }
    return 0;
  }

  /// Puts the panel's answer [j] together with what is running here.
  static UpdateInfo read(
    Map<String, dynamic> j, {
    required String current,
    required String platform,
    required bool overHttps,
    @visibleForTesting BigInt? key,
  }) {
    final latest = (j['latest'] ?? '') as String;
    final link = (j['url'] ?? '') as String;
    final hash = normaliseHash(j['sha256']);
    final signature = UpdateSignature.of(Uri.tryParse(link));
    // Decided here rather than taken from the panel's `update_available`.
    // Older panels answer that flag by comparing against whatever version
    // string they were sent, and they have no idea a build number exists —
    // so an app that has already updated keeps being told to update.
    return UpdateInfo(
      available: compareVersions(latest, current) > 0,
      latest: latest,
      current: current,
      url: signature.isEmpty ? link : link.split('#').first,
      notes: (j['notes'] ?? '') as String,
      mandatory: (j['mandatory'] ?? false) as bool,
      sha256: hash,
      trustedSource: overHttps,
      signature: signature,
      signed: UpdateSignature.valid(signature,
          platform: platform, version: latest, sha256: hash, key: key),
    );
  }

  static Future<UpdateInfo> check(PanelApi api) async {
    // The store owns updates in the Play build, and it is better at it than we
    // are: telling someone a version exists that the app is forbidden to fetch
    // is a dead end with a button on it.
    if (!kSelfUpdate) return UpdateInfo.none;
    try {
      final info = await PackageInfo.fromPlatform();
      final current = versionOf(info);
      final j = await api.checkUpdate(platformKey, current);

      final latest = (j['latest'] ?? '') as String;
      if (latest.isEmpty) return UpdateInfo.none;

      return read(
        j,
        current: current,
        platform: platformKey,
        overHttps: api.baseUrl.toLowerCase().startsWith('https://'),
      );
    } catch (_) {
      // An unreachable or older panel simply means "no update information".
      return UpdateInfo.none;
    }
  }

  /// A usable SHA-256 in lower-case hex, or '' for anything else.
  static String normaliseHash(Object? raw) {
    final s = (raw is String ? raw : '').trim().toLowerCase();
    return RegExp(r'^[0-9a-f]{64}$').hasMatch(s) ? s : '';
  }

  /// Throws unless [file] hashes to [expected].
  static Future<void> verifyFile(File file, String expected) async {
    final actual = (await sha256.bind(file.openRead()).first).toString();
    if (actual != expected) {
      throw const UpdateDownloadException(
          'The downloaded file is not the one your provider published, so it '
          'was deleted and not installed. Try again, or ask your provider.');
    }
  }

  // ── Downloading and installing ─────────────────────────────────────────────

  static const _channel = MethodChannel('app.veil/updates');

  /// Where downloads land. App-private on Android so no storage permission is
  /// needed; the FileProvider hands the installer a grant for it.
  static Future<Directory> _downloadDir() async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}${Platform.pathSeparator}updates');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// The build [info] describes, when an earlier run already fetched it whole.
  static Future<File?> downloaded(UpdateInfo info) async {
    if (info.sha256.isEmpty) return null;
    try {
      final dir = await _downloadDir();
      final f = File('${dir.path}${Platform.pathSeparator}${_fileName(info)}');
      if (!await f.exists()) return null;
      await verifyFile(f, info.sha256);
      return f;
    } catch (_) {
      return null;
    }
  }

  /// Deletes installers other than [keep] from the updates folder. Each is
  /// tens of megabytes and of no use once a newer one is there.
  static Future<void> tidy({File? keep}) async {
    if (!Platform.isWindows) return;
    try {
      final dir = await _downloadDir();
      await for (final f in dir.list()) {
        if (f is! File || f.path == keep?.path) continue;
        final name = f.uri.pathSegments.last;
        if (!RegExp(r'^sentinelle-[0-9._-]+\.exe$').hasMatch(name)) continue;
        await f.delete();
      }
    } catch (_) {
      // Still open, or already gone. The next update tries again.
    }
  }

  static String _fileName(UpdateInfo info) {
    final fromUrl = Uri.parse(info.url).pathSegments.isEmpty
        ? ''
        : Uri.parse(info.url).pathSegments.last;
    // Taken from a server, and about to become a path: keep the plain
    // characters only, so it cannot climb out of the updates folder.
    final safe = fromUrl.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final wanted =
        Platform.isAndroid ? '.apk' : (Platform.isWindows ? '.exe' : '');
    if (safe.contains('.') &&
        !safe.startsWith('.') &&
        safe.toLowerCase().endsWith(wanted)) {
      return safe;
    }
    final ext = Platform.isAndroid ? 'apk' : (Platform.isWindows ? 'exe' : 'bin');
    final version = info.latest.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return 'sentinelle-$version.$ext';
  }

  /// Fetches the published build, reporting progress 0…1.
  ///
  /// Streamed rather than buffered: an APK or installer is tens of megabytes,
  /// and holding one in memory on a phone to then write it out is a needless
  /// way to be killed.
  static Future<File> download(
    UpdateInfo info, {
    void Function(double progress, int received, int total)? onProgress,
  }) async {
    final dir = await _downloadDir();
    final target = File('${dir.path}${Platform.pathSeparator}${_fileName(info)}');
    final partial = File('${target.path}.part');

    // Through the tunnel when one is up — the same reasoning as the panel
    // itself: an update the user cannot reach is not an update.
    final client = IOClient(LocalProxy.client());
    try {
      final res = await client
          .send(http.Request('GET', Uri.parse(info.url)))
          .timeout(const Duration(seconds: 60));
      if (res.statusCode >= 400) {
        throw UpdateDownloadException(
            'The download link returned HTTP ${res.statusCode}.');
      }

      final total = res.contentLength ?? 0;
      var received = 0;
      final sink = partial.openWrite();
      try {
        await for (final chunk in res.stream) {
          sink.add(chunk);
          received += chunk.length;
          onProgress?.call(
            total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0,
            received,
            total,
          );
        }
      } finally {
        await sink.close();
      }

      if (total > 0 && received != total) {
        throw const UpdateDownloadException(
            'The download was cut short. Try again.');
      }
      // Checked before the rename, so a file that fails never exists under a
      // name the installer would be given.
      if (info.sha256.isNotEmpty) await verifyFile(partial, info.sha256);

      // Only now is it a complete file. Renaming last means an interrupted
      // download can never be handed to the installer.
      if (await target.exists()) await target.delete();
      await partial.rename(target.path);
      return target;
    } on UpdateDownloadException {
      rethrow;
    } catch (e) {
      throw UpdateDownloadException('Could not download the update: $e');
    } finally {
      client.close();
      if (await partial.exists()) {
        try {
          await partial.delete();
        } catch (_) {}
      }
    }
  }

  /// Hands the downloaded build to whatever installs software on this platform.
  ///
  /// Returns true when the app should now quit: a Windows installer cannot
  /// replace files that are still open, and Android's package installer takes
  /// over the screen either way.
  static Future<bool> install(File file, UpdateInfo info) async {
    // It may have been lying there since yesterday.
    if (info.sha256.isNotEmpty) await verifyFile(file, info.sha256);

    if (Platform.isAndroid) {
      // The system installer shows its own confirmation, so this is a request
      // to open it rather than an install happening behind the user's back.
      await _channel.invokeMethod<void>('install', {'path': file.path});
      return false;
    }
    if (Platform.isWindows) {
      // Through the shell: the installer needs administrator rights, and
      // Windows refuses to start such a program directly from an app without
      // them. /SILENT shows only a progress window, and /RELAUNCH is ours —
      // see sentinelle.iss.
      if (!Elevation.open(file.path, '/SILENT /RELAUNCH=1')) {
        throw const UpdateDownloadException(
            'Windows did not start the installer. Try again, and allow it when '
            'Windows asks.');
      }
      return true;
    }
    // Linux and macOS builds are archives and disk images — there is nothing
    // sensible to run, so reveal the file and let the user take it from there.
    await Process.start(
      Platform.isMacOS ? 'open' : 'xdg-open',
      [file.parent.path],
      mode: ProcessStartMode.detached,
    );
    return false;
  }
}

class UpdateDownloadException implements Exception {
  const UpdateDownloadException(this.message);
  final String message;

  @override
  String toString() => message;
}
