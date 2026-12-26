import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

/// The ad and tracker list, as a file the desktop core can open.
///
/// Built by tool/build_ad_list.py and shipped inside the app: fetching it at
/// connect time would tell the network that a VPN is about to start, and fail
/// exactly where the source is blocked.
class AdList {
  AdList._();

  static const asset = 'assets/ads.srs';

  static Future<String>? _ready;

  /// Set by tests that run without Flutter's asset bundle.
  static String? override;

  static Future<String> path() async =>
      override ??
      await (_ready ??= _unpack().onError((Object e, st) {
        _ready = null;
        Error.throwWithStackTrace(e, st);
      }));

  static Future<String> _unpack() async {
    final data = await rootBundle.load(asset);
    final dir = await getApplicationSupportDirectory();
    final file = File('${dir.path}${Platform.pathSeparator}ads.srs');
    // An unchanged file is left alone: a running core may have it open.
    if (!await file.exists() || await file.length() != data.lengthInBytes) {
      await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
    }
    return file.path;
  }
}
