import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../services/storage.dart';

/// The photographs of the Earth and the shader that lights them.
///
/// Shared by every page that shows the globe, and let go a while after the
/// last one is closed: they are the largest thing the app keeps in memory.
class EarthPictures extends ChangeNotifier {
  EarthPictures._();
  static final EarthPictures I = EarthPictures._();

  /// Off in widget tests, which have no use for photographs on every pump.
  static bool enabled = !Platform.environment.containsKey('FLUTTER_TEST');

  static const _keep = Duration(seconds: 90);

  ui.FragmentProgram? _program;
  ui.Image? day, sky, daySmall, skySmall, dayNear, skyNear;

  /// What [dayNear] and [skyNear] cover, in map space (0..1 both ways).
  ui.Rect? near;

  bool _failed = false;
  bool _loading = false;
  int _users = 0;
  Timer? _drop;
  Object? _nearJob;
  (int, int)? _wanted;

  /// The graphics driver could not do it: show the flat map instead.
  bool get failed => _failed || _crashes;

  static const _patience = 2;
  bool _proven = false;

  /// It took the app down with it, the last times it was tried.
  bool get _crashes => !_proven && Storage.I.earthTries >= _patience;

  /// It has been on screen a while, or the user left of their own accord.
  void proven() {
    if (_proven) return;
    _proven = true;
    Storage.I.setEarthTries(0);
  }

  @visibleForTesting
  void forget() {
    _clear();
    _drop?.cancel();
    _failed = _proven = _loading = false;
    _users = 0;
  }
  bool get ready => day != null && sky != null && _program != null;

  ui.FragmentShader? shader() => _program?.fragmentShader();

  void hold() {
    _users++;
    _drop?.cancel();
    if (!ready) _load();
  }

  void release() {
    _users--;
    _drop?.cancel();
    if (_users <= 0) _drop = Timer(_keep, _clear);
  }

  Future<void> _load() async {
    if (_loading || _failed) return;
    _loading = true;
    if (!_proven) unawaited(Storage.I.setEarthTries(Storage.I.earthTries + 1));
    try {
      _program ??= await ui.FragmentProgram.fromAsset('shaders/earth.frag');
      final got = await Future.wait([
        for (final wide in const [null, 2048])
          for (final name in const ['day', 'night'])
            _open('assets/earth/$name.jpg', wide),
      ]);
      day = got[0];
      sky = got[1];
      daySmall = got[2];
      skySmall = got[3];
      if (_users <= 0) _clear();
    } catch (e) {
      debugPrint('The Earth could not be drawn: $e');
      _failed = true;
    }
    _loading = false;
    notifyListeners();
  }

  /// The drawing itself failed.
  void giveUp(Object e) {
    if (_failed) return;
    debugPrint('The Earth could not be drawn: $e');
    _failed = true;
    scheduleMicrotask(notifyListeners);
  }

  static bool get hasDetail =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  static const _tile = 2048, _cols = 4, _rows = 2;

  /// Fetches the full-size pictures for the half of the world around
  /// [centre] (map space). Two at a quarter of the world cost what the whole
  /// of one would, and nothing outside them is in view.
  Future<void> wantNear(ui.Offset centre) async {
    if (!hasDetail || !ready) return;
    _dropNear?.cancel();
    _dropNear = null;
    const w = 0.5, h = 0.5;
    // Rounded, so that swaying does not fetch it over and over.
    final left = ((centre.dx - w / 2) * 32).round();
    final top = ((centre.dy - h / 2) * 32).round().clamp(0, 16);
    final had = _wanted;
    if (had != null &&
        ((left - had.$1 + 16) % 32 - 16).abs() <= 2 &&
        (top - had.$2).abs() <= 2) {
      return;
    }
    _wanted = (left, top);
    final job = _nearJob = Object();
    final box = ui.Rect.fromLTWH((left / 32) % 1, top / 32, w, h);
    try {
      final d = await _join('day', box);
      if (!identical(job, _nearJob)) return d.dispose();
      final s = await _join('night', box);
      if (!identical(job, _nearJob)) {
        d.dispose();
        return s.dispose();
      }
      dayNear?.dispose();
      skyNear?.dispose();
      dayNear = d;
      skyNear = s;
      near = box;
      notifyListeners();
    } catch (e) {
      debugPrint('No close-up of the Earth: $e');
    }
  }

  static Future<ui.Image> _join(String name, ui.Rect box) async {
    const wide = _tile * _cols, high = _tile * _rows;
    final x0 = (box.left * wide).round(), y0 = (box.top * high).round();
    final w = (box.width * wide).round(), h = (box.height * high).round();
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec);
    final open = <ui.Image>[];
    for (var c = x0 ~/ _tile; c * _tile < x0 + w; c++) {
      for (var r = y0 ~/ _tile; r < _rows && r * _tile < y0 + h; r++) {
        final img = await _open(
            'assets/earth/${name}_${r * _cols + c % _cols}.jpg');
        open.add(img);
        canvas.drawImage(
          img,
          ui.Offset((c * _tile - x0).toDouble(), (r * _tile - y0).toDouble()),
          ui.Paint(),
        );
      }
    }
    final pic = rec.endRecording();
    try {
      return await pic.toImage(w, h);
    } finally {
      pic.dispose();
      for (final i in open) {
        i.dispose();
      }
    }
  }

  static Future<ui.Image> _open(String asset, [int? wide]) async {
    final data = await rootBundle.load(asset);
    final codec =
        await ui.instantiateImageCodec(Uint8List.sublistView(data),
            targetWidth: wide);
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }

  Timer? _dropNear;

  /// The window is small again. Kept a moment, in case it is only passing.
  void doneNear() {
    if (_wanted == null || _dropNear != null) return;
    _dropNear = Timer(const Duration(seconds: 10), _clearNear);
  }

  void _clearNear() {
    _dropNear?.cancel();
    _dropNear = null;
    _nearJob = null;
    _wanted = null;
    near = null;
    dayNear?.dispose();
    skyNear?.dispose();
    dayNear = skyNear = null;
  }

  void _clear() {
    _clearNear();
    for (final i in [day, sky, daySmall, skySmall]) {
      i?.dispose();
    }
    day = sky = daySmall = skySmall = null;
  }
}
