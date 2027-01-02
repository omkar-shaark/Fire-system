import 'package:flutter/material.dart';

import '../../core/theme/palette.dart';

/// The SAARK Fire mark: a shield with a flame.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 36});

  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size),
      painter: _ShieldPainter(context.palette.accentFill, context.palette.accent),
    ),
  );
}

class _ShieldPainter extends CustomPainter {
  const _ShieldPainter(this.fill, this.edge);

  final Color fill;
  final Color edge;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 32);
    final shield =
        Path()
          ..moveTo(16, 1.5)
          ..cubicTo(19.5, 4.2, 23.5, 5.4, 28, 5.6)
          ..lineTo(28, 15)
          ..cubicTo(28, 22.5, 23, 28, 16, 30.5)
          ..cubicTo(9, 28, 4, 22.5, 4, 15)
          ..lineTo(4, 5.6)
          ..cubicTo(8.5, 5.4, 12.5, 4.2, 16, 1.5)
          ..close();
    final flame =
        Path()
          ..moveTo(16.8, 7.5)
          ..cubicTo(17.4, 11.3, 22, 13, 22, 18)
          ..cubicTo(22, 21.6, 19.4, 24, 16, 24)
          ..cubicTo(12.6, 24, 10, 21.6, 10, 18.2)
          ..cubicTo(10, 15.8, 11.3, 14.2, 12.5, 12.9)
          ..cubicTo(12.8, 14.3, 13.4, 15.1, 14.3, 15.6)
          ..cubicTo(14, 12.6, 14.8, 9.6, 16.8, 7.5)
          ..close();
    canvas
      ..drawPath(shield, Paint()..color = fill)
      ..drawPath(
        shield,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = edge,
      )
      ..drawPath(flame, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_ShieldPainter old) => old.fill != fill || old.edge != edge;
}
