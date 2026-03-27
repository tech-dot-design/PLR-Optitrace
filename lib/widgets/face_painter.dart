// ─────────────────────────────────────────────────────────────────
//  widgets/face_painter.dart
//  Draws a corner-bracket overlay around the detected eye region.
// ─────────────────────────────────────────────────────────────────
import 'package:flutter/material.dart';

class FacePainter extends CustomPainter {
  final Rect? rect;
  FacePainter(this.rect);

  @override
  void paint(Canvas canvas, Size size) {
    if (rect == null) return;

    const color  = Color(0xFF00D4FF);
    const length = 14.0; // corner bracket arm length
    const width  =  2.0;

    final paint = Paint()
      ..color       = color
      ..strokeWidth = width
      ..style       = PaintingStyle.stroke
      ..strokeCap   = StrokeCap.round;

    // Outer glow
    final glow = Paint()
      ..color       = color.withOpacity(0.15)
      ..strokeWidth = 8
      ..style       = PaintingStyle.stroke;

    canvas.drawRect(rect!, glow);

    final r = rect!;

    // Draw four corner brackets
    void corner(Offset o, double dx, double dy) {
      canvas.drawLine(o, o.translate(dx, 0), paint);
      canvas.drawLine(o, o.translate(0, dy), paint);
    }

    corner(r.topLeft,     length,  length);
    corner(r.topRight,   -length,  length);
    corner(r.bottomLeft,  length, -length);
    corner(r.bottomRight,-length, -length);

    // Centre cross-hair dot
    canvas.drawCircle(
      rect!.center, 2,
      Paint()..color = color..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(FacePainter old) => old.rect != rect;
}