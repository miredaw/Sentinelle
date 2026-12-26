import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Iran's flag with the lion and sun.
///
/// Drawn here because the flag package only carries the current state flag.
class IranFlag extends StatelessWidget {
  const IranFlag({super.key, this.width = 30, this.height = 20});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size(width, height), painter: const _IranFlagPainter());
}

class _IranFlagPainter extends CustomPainter {
  const _IranFlagPainter();

  static const _gold = Color(0xFFF2B51D);
  static const _dark = Color(0xFF7A4A08);

  @override
  void paint(Canvas canvas, Size size) {
    final band = size.height / 3;
    for (final (i, colour) in const [
      Color(0xFF239F40), Color(0xFFFFFFFF), Color(0xFFDA0000),
    ].indexed) {
      canvas.drawRect(
          Rect.fromLTWH(0, band * i, size.width, band + (i < 2 ? 0.5 : 0)),
          Paint()..color = colour);
    }

    // The emblem is laid out on a 100 x 100 field in the middle. It is larger
    // than the white band allows on paper: at flag-icon size it would be
    // a yellow dot otherwise.
    final side = size.height * 0.62;
    canvas.save();
    canvas.translate((size.width - side) / 2, (size.height - side) / 2);
    canvas.scale(side / 100);

    final gold = Paint()..color = _gold;
    final edge = Paint()
      ..color = _dark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    // Sun, rising behind the back.
    const sun = Offset(60, 34);
    final rays = Path();
    const count = 24;
    for (var i = 0; i <= count * 2; i++) {
      final a = math.pi * i / count;
      final r = i.isEven ? 32.0 : 21.0;
      final p = sun + Offset(math.cos(a), math.sin(a)) * r;
      i == 0 ? rays.moveTo(p.dx, p.dy) : rays.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(rays, gold);
    canvas.drawPath(rays, edge..strokeWidth = 1.4);
    canvas.drawCircle(sun, 18, gold);
    canvas.drawCircle(sun, 18, edge);
    edge.strokeWidth = 2.2;

    // Lion, walking to the left with its tail raised.
    final tail = Path()
      ..moveTo(87, 62)
      ..cubicTo(101, 58, 90, 44, 95, 32)
      ..cubicTo(96, 27, 101, 26, 100, 21);
    canvas.drawPath(tail, Paint()
      ..color = _dark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.4
      ..strokeCap = StrokeCap.round);
    canvas.drawPath(tail, Paint()
      ..color = _gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.8
      ..strokeCap = StrokeCap.round);

    final body = Path()
      ..moveTo(34, 50)
      ..cubicTo(50, 55, 66, 50, 80, 52)
      ..cubicTo(90, 54, 92, 63, 89, 71)
      ..lineTo(92, 82)
      ..lineTo(90, 94)
      ..lineTo(80, 94)
      ..lineTo(82, 84)
      ..lineTo(75, 75)
      ..lineTo(70, 84)
      ..lineTo(70, 94)
      ..lineTo(60, 94)
      ..lineTo(62, 76)
      ..cubicTo(54, 79, 47, 78, 42, 76)
      ..lineTo(42, 94)
      ..lineTo(32, 94)
      ..lineTo(32, 76)
      // The raised paw that holds the sword.
      ..lineTo(24, 72)
      ..lineTo(13, 74)
      ..lineTo(9, 66)
      ..lineTo(22, 61)
      ..close();
    canvas.drawPath(body, gold);
    canvas.drawPath(body, edge);

    // Mane and face.
    final mane = Path();
    const head = Offset(29, 45);
    for (var i = 0; i <= 28; i++) {
      final a = 2 * math.pi * i / 28;
      final p = head +
          Offset(math.cos(a) * (i.isEven ? 19 : 15.5),
              math.sin(a) * (i.isEven ? 21 : 17));
      i == 0 ? mane.moveTo(p.dx, p.dy) : mane.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(mane, Paint()..color = const Color(0xFFD9920F));
    canvas.drawPath(mane, edge);
    canvas.drawOval(
        Rect.fromCenter(center: head.translate(-3, 0), width: 20, height: 24),
        gold);
    final ink = Paint()..color = _dark;
    canvas.drawCircle(const Offset(22, 41), 1.9, ink);
    canvas.drawCircle(const Offset(30, 41), 1.9, ink);
    canvas.drawPath(
        Path()
          ..moveTo(23, 48)
          ..lineTo(29, 48)
          ..lineTo(26, 52)
          ..close(),
        ink);

    // Curved sword.
    final sword = Path()
      ..moveTo(10, 72)
      ..cubicTo(2, 52, 0, 28, 14, 8)
      ..cubicTo(7, 30, 9, 50, 15, 69)
      ..close();
    canvas.drawPath(sword, Paint()..color = const Color(0xFFE9EDF2));
    canvas.drawPath(sword, edge..strokeWidth = 1.8);
    canvas.drawLine(const Offset(5, 74), const Offset(19, 68),
        edge..strokeWidth = 3.6);

    canvas.restore();
  }

  @override
  bool shouldRepaint(_IranFlagPainter old) => false;
}
