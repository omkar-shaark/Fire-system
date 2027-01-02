import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A large pump impeller running off the corner of the sign-in screen.
class ImpellerBackdrop extends StatelessWidget {
  const ImpellerBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: CustomPaint(painter: const _ImpellerPainter(), child: child),
  );
}

class _ImpellerPainter extends CustomPainter {
  const _ImpellerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFF235A87);
    final radius = math.max(size.height * 0.62, 190.0);
    final blade = Path()
      ..moveTo(0, -3)
      ..cubicTo(1, -9, 6, -14, 12, -12.5)
      ..cubicTo(10, -8, 7, -4, 2.6, -1.5)
      ..close();
    canvas
      ..translate(size.width - radius * 0.28, size.height - radius * 0.3)
      ..scale(radius / 21)
      ..drawCircle(
        Offset.zero,
        20.2,
        Paint()
          ..color = paint.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    for (var i = 0; i < 5; i++) {
      canvas
        ..drawPath(blade, paint)
        ..rotate(2 * math.pi / 5);
    }
    canvas.drawCircle(Offset.zero, 3.4, paint);
  }

  @override
  bool shouldRepaint(_ImpellerPainter old) => false;
}
