import 'dart:math' as math;
import 'dart:ui';

import '../../services/geo/world_atlas.dart' show LonLat;

const _rad = math.pi / 180;

double _mix(double a, double b, double t) => a + (b - a) * t;

double _smooth(double from, double to, double x) {
  final t = ((x - from) / (to - from)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

/// The shortest way round from one longitude to another, -180..180.
double turn(double from, double to) => (to - from + 540) % 360 - 180;

/// A point on, or above, a globe of radius one.
typedef Point3 = ({double x, double y, double z});

Point3 onGlobe(LonLat p) {
  final lat = p.dy * _rad, lon = p.dx * _rad;
  return (
    x: math.cos(lat) * math.sin(lon),
    y: math.sin(lat),
    z: math.cos(lat) * math.cos(lon),
  );
}

/// Degrees between two places, seen from the middle of the Earth.
double apart(LonLat a, LonLat b) {
  final p = onGlobe(a), q = onGlobe(b);
  return math.acos((p.x * q.x + p.y * q.y + p.z * q.z).clamp(-1.0, 1.0)) / _rad;
}

/// Where the globe sits in the page and which way it faces.
class EarthCamera {
  const EarthCamera({
    required this.centre,
    required this.radius,
    required this.lon,
    required this.lat,
  });

  final Offset centre;
  final double radius;

  /// The place under the camera, in degrees.
  final double lon, lat;

  /// The view to end up at.
  ///
  /// [z] runs from the whole globe (0) to the route seen from low orbit (1).
  /// [area] is the part of the page left free by the sidebar, and [top] the
  /// height the bar across it takes; the ends of the route stay above the
  /// panels that cover [bottom] of it.
  static EarthCamera aim({
    required Rect area,
    required double top,
    double bottom = 0,
    required double z,
    LonLat? home,
    LonLat? place,
    double sway = 0,
  }) {
    final to = place ?? home ?? const Offset(35, 34);
    final from = home ?? to;
    final gap = apart(from, to);
    // A long way needs a wider view, and the far side of the world needs the
    // whole globe again, or one end drops behind the horizon.
    // So does one from north to south, which the page has less height for.
    final far = _smooth(45, 80, gap);
    final across = math.max(
      _smooth(75, 105, gap),
      _smooth(36, 60, (from.dy - to.dy).abs()),
    );

    final w = area.width, h = area.height;
    final wholeTop = math.max(h * 0.17, top + 6);
    final whole = math.min((h * 1.08 - wholeTop) / 2, w * 0.42);
    final wholeY = area.top + wholeTop + whole;
    final near = _mix(
      // Upright, on a phone, only the width is there to work with.
      h > w
          ? _mix(w * 0.95, w * 0.52, far)
          : _mix(math.max(w * 0.74, h * 0.98), w * 0.50, far),
      whole * 1.12,
      across,
    );
    final nearY = area.top + math.max(h * 0.185, top + 12) + near;

    final north = math.max(from.dy, to.dy);
    final low = math.max(
      (from.dy + to.dy) / 2 - _mix(41, 47, far),
      north - 57,
    );
    final p = onGlobe(from), q = onGlobe(to);
    final my = p.y + q.y;
    final ml = math.sqrt(
        math.pow(p.x + q.x, 2) + my * my + math.pow(p.z + q.z, 2));
    // Halfway along the way itself: for a long one that is nowhere near the
    // average of the two ends.
    final midLat = ml < 0.01 ? 0.0 : math.asin((my / ml).clamp(-1.0, 1.0)) / _rad;
    final flatLon = from.dx + turn(from.dx, to.dx) / 2;
    final wayLon = ml < 0.01
        ? flatLon
        : math.atan2(p.x + q.x, p.z + q.z) / _rad;
    final midLon = flatLon + turn(flatLon, wayLon) * across;
    final routeLat = _mix(low, midLat, across).clamp(-80.0, 80.0);

    final startLon = to.dx - 14 + sway * 12;
    EarthCamera facing(double lat) => EarthCamera(
          centre: Offset(area.center.dx, _mix(wholeY, nearY, z)),
          radius: _mix(whole, near, z),
          lon: startLon + turn(startLon, midLon + sway * 1.1) * z,
          lat: lat,
        );

    // Looking from further south lifts everything up the page, until the
    // northern end is about to go over the horizon.
    final floor = area.bottom - bottom - 46;
    var lat = _mix((to.dy - 13).clamp(-60.0, 60.0), routeLat, z);
    var view = facing(lat);
    double lowest(EarthCamera c) => math.max(
        c.project(q).$1.dy, z < 0.02 ? 0 : _mix(0, c.project(p).$1.dy, z));
    double edge(EarthCamera c) => z < 0.5
        ? c.project(q).$2
        : math.min(c.project(p).$2, c.project(q).$2);
    for (var i = 0; i < 40 && bottom > 0 && lowest(view) > floor; i++) {
      final next = facing(lat - 1);
      if (north - lat > 62 || lat < -80 || edge(next) < 0.2) break;
      lat -= 1;
      view = next;
    }
    return view;
  }

  /// Zoomed in by hand around [about], and turned by a drag.
  EarthCamera moved({
    double zoom = 1,
    Offset about = Offset.zero,
    Offset turned = Offset.zero,
  }) =>
      EarthCamera(
        centre: about + (centre - about) * zoom,
        radius: radius * zoom,
        lon: lon + turned.dx,
        lat: (lat + turned.dy).clamp(-85.0, 85.0),
      );

  /// Screen position, and how far in front of the globe's middle it is.
  (Offset, double) project(Point3 v) {
    final a = lon * _rad, b = lat * _rad;
    final x = v.x * math.cos(a) - v.z * math.sin(a);
    final z = v.x * math.sin(a) + v.z * math.cos(a);
    return (
      centre +
          Offset(x, -(v.y * math.cos(b) - z * math.sin(b))) * radius,
      v.y * math.sin(b) + z * math.cos(b),
    );
  }

  /// Not hidden behind the globe.
  bool sees((Offset, double) p) =>
      p.$2 > 0 || (p.$1 - centre).distance > radius;

  /// The furthest anything on screen has moved since [o], in pixels.
  double shift(EarthCamera o) =>
      (centre - o.centre).distance +
      (radius - o.radius).abs() +
      (turn(o.lon, lon).abs() + (lat - o.lat).abs()) * _rad * radius;
}

/// The way through space between two places: up, over and down again.
class EarthRoute {
  EarthRoute(LonLat from, LonLat to)
      : _a = onGlobe(from),
        _b = onGlobe(to),
        _angle = apart(from, to) * _rad;

  final Point3 _a, _b;
  final double _angle;

  /// Two ends in one city have no way worth drawing.
  bool get tooShort => _angle < 0.006;

  Point3 at(double t) {
    final s = math.sin(_angle);
    // Exactly opposite places have no single shortest way.
    final n = s.abs() < 1e-4 ? 1e-4 : s;
    final i = math.sin((1 - t) * _angle) / n, j = math.sin(t * _angle) / n;
    final lift = 1 + math.sin(t * math.pi) * (0.035 + math.min(0.1, _angle * 0.09));
    return (
      x: (_a.x * i + _b.x * j) * lift,
      y: (_a.y * i + _b.y * j) * lift,
      z: (_a.z * i + _b.z * j) * lift,
    );
  }
}

/// A ring lying on the ground around [p], [reach] radii wide.
List<Point3> ringAround(LonLat p, double reach) {
  final n = onGlobe(p);
  final lon = p.dx * _rad;
  final q = (x: math.cos(lon), y: 0.0, z: -math.sin(lon));
  final m = (
    x: n.y * q.z - n.z * q.y,
    y: n.z * q.x - n.x * q.z,
    z: n.x * q.y - n.y * q.x,
  );
  final c = math.cos(reach), s = math.sin(reach);
  return [
    for (var i = 0; i <= 40; i++)
      () {
        final a = i / 40 * 2 * math.pi, u = math.cos(a) * s, v = math.sin(a) * s;
        return (
          x: n.x * c + q.x * u + m.x * v,
          y: n.y * c + q.y * u + m.y * v,
          z: n.z * c + q.z * u + m.z * v,
        );
      }(),
  ];
}
