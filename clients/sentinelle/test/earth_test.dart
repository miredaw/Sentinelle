import 'package:flutter/material.dart' show MaterialApp;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show ListenableBuilder, SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veil_client/models/models.dart';
import 'package:veil_client/screens/shell.dart';
import 'package:veil_client/services/storage.dart';
import 'package:veil_client/state/app_state.dart';
import 'package:veil_client/theme.dart';
import 'package:veil_client/widgets/earth/earth_camera.dart';
import 'package:veil_client/widgets/earth/earth_pictures.dart';
import 'package:veil_client/widgets/earth/earth_view.dart';
import 'package:veil_client/widgets/map/map_canvas.dart';
import 'package:veil_client/widgets/map/server_nodes.dart';

import 'support/fake_engine.dart';

ServerConfig _server(int id, String name, String cc) => ServerConfig.fromJson({
      'id': id,
      'tag': 'in-$id',
      'name': name,
      'country': cc,
      'protocol': 'vless',
      'network': 'tcp',
      'security': 'reality',
      'address': '10.0.0.$id',
      'port': 443,
      'outbound': const {},
    });

void main() {
  group('camera', () {
    // (page, free area, top bar, bottom panels)
    final pages = {
      'window': (const Rect.fromLTRB(210, 0, 1020, 660), 124.0, 285.0),
      'maximised': (const Rect.fromLTRB(210, 0, 1920, 1000), 124.0, 285.0),
      'folded menu': (const Rect.fromLTRB(62, 0, 1020, 660), 124.0, 285.0),
      'phone': (const Rect.fromLTRB(0, 0, 400, 850), 160.0, 490.0),
    };

    for (final MapEntry(key: name, value: (area, top, bottom))
        in pages.entries) {
      test('$name: both ends of every route are in sight', () {
        for (final from in ['TR', 'IR', 'DE', 'AE']) {
          for (final to in countryCentroid.keys) {
            final a = countryCentroid[from]!, b = countryCentroid[to]!;
            // Past this there is no view with both on it.
            if (apart(a, b) > 135) continue;
            final cam = EarthCamera.aim(
                area: area, top: top, bottom: bottom, z: 1, home: a, place: b);
            for (final p in [a, b]) {
              final (at, depth) = cam.project(onGlobe(p));
              expect(depth, greaterThan(0), reason: '$from to $to: behind');
              expect(at.dx, inInclusiveRange(area.left, area.right),
                  reason: '$from to $to: off the side');
              expect(at.dy, inInclusiveRange(area.top + top * 0.9, area.bottom),
                  reason: '$from to $to: under the bar');
            }
          }
        }
      });

      test('$name: Iran from Türkiye is clear of the panels', () {
        final cam = EarthCamera.aim(
          area: area,
          top: top,
          bottom: bottom,
          z: 1,
          home: countryCentroid['TR'],
          place: const Offset(51.4, 35.7),
        );
        for (final p in [countryCentroid['TR']!, const Offset(51.4, 35.7)]) {
          expect(cam.project(onGlobe(p)).$1.dy,
              lessThanOrEqualTo(area.bottom - bottom));
        }
      });
    }

    test('goes the short way over the date line', () {
      expect(turn(170, -170), closeTo(20, 1e-9));
      expect(turn(-170, 170), closeTo(-20, 1e-9));
    });

    test('a route starts and ends on the ground and is lifted between', () {
      final r = EarthRoute(const Offset(35, 39), const Offset(140, 36));
      double height(Point3 p) => p.x * p.x + p.y * p.y + p.z * p.z;
      expect(height(r.at(0)), closeTo(1, 1e-6));
      expect(height(r.at(1)), closeTo(1, 1e-6));
      expect(height(r.at(0.5)), greaterThan(1.05));
      expect(r.tooShort, isFalse);
      expect(EarthRoute(const Offset(35, 39), const Offset(35, 39)).tooShort,
          isTrue);
    });
  });

  group('page', () {
    setUp(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('window_manager'),
              (call) async => call.method == 'isMaximized' ? false : null);
      Storage.resetForTests();
      SharedPreferences.setMockInitialValues({
        'guard_dns': false,
        'guard_ipv6': false,
        'guard_webrtc': false,
        'guard_timezone': false,
      });
      await Storage.init();
      EarthPictures.enabled = true;
      EarthPictures.I.forget();
    });
    tearDown(() {
      EarthPictures.I.forget();
      EarthPictures.enabled = false;
    });

    Future<AppState> show(WidgetTester tester, Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = AppState(engine: FakeVpnEngine())
        ..authStage = AuthStage.loggedIn;
      state.seedSource(servers: [
        _server(1, 'Germany · Frankfurt', 'DE'),
        _server(2, 'Japan · Tokyo', 'JP'),
      ], origin: const ClientOrigin(ip: '85.100.1.2', country: 'TR'));
      await tester.pumpWidget(MaterialApp(
        theme: buildVeilTheme(),
        home: ListenableBuilder(
          listenable: state,
          builder: (context, _) => VeilShell(state: state),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 300));
      return state;
    }

    Future<void> done(WidgetTester tester, AppState state) async {
      await tester.pumpWidget(const SizedBox());
      EarthPictures.I.forget();
      state.dispose();
    }

    for (final (name, size) in [
      ('window', const Size(1020, 700)),
      ('phone', const Size(400, 880)),
    ]) {
      testWidgets('$name shows the Earth, and the map once it is turned off',
          (tester) async {
        final state = await show(tester, size);
        expect(tester.takeException(), isNull);
        expect(find.byType(EarthView), findsOneWidget);
        expect(find.byType(MapCanvas), findsNothing);

        await state.setRealEarth(false);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(EarthView), findsNothing);
        expect(find.byType(MapCanvas), findsOneWidget);
        await done(tester, state);
      });
    }

    testWidgets('a graphics driver that fails gets the map', (tester) async {
      final state = await show(tester, const Size(1020, 700));
      EarthPictures.I.giveUp('test');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(EarthView), findsNothing);
      expect(find.byType(MapCanvas), findsOneWidget);
      await done(tester, state);
    });

    testWidgets('an app that keeps dying while drawing it stops trying',
        (tester) async {
      await Storage.I.setEarthTries(2);
      final state = await show(tester, const Size(1020, 700));
      expect(find.byType(EarthView), findsNothing);
      expect(find.byType(MapCanvas), findsOneWidget);

      // Asking for it again is allowed.
      await state.setRealEarth(true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(EarthView), findsOneWidget);
      await done(tester, state);
    });

    testWidgets('a flag changes the server', (tester) async {
      final state = await show(tester, const Size(1020, 700));
      final other =
          state.servers.firstWhere((s) => s.id != state.selectedServer?.id);
      await tester.tap(find.bySemanticsLabel(other.displayName));
      await tester.pump(const Duration(milliseconds: 100));
      expect(state.selectedServer?.id, other.id);
      await done(tester, state);
    });
  });
}
