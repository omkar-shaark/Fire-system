import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/theme/palette.dart';

/// The drawing kit of the equipment illustrations: shaded metal parts with a
/// fine outline, as in a technical catalogue. Light falls from the upper left.
class Blueprint {
  Blueprint(this.canvas, this.palette, this.accent);

  final Canvas canvas;
  final Palette palette;

  /// Color of the system. Housings are painted in a muted shade of it.
  final Color accent;

  late final _stroke =
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..strokeJoin = StrokeJoin.round
        ..color = palette.outline;

  List<Color> _tones(bool painted) {
    Color mix(Color metal, double share) => painted ? Color.lerp(metal, accent, share)! : metal;
    return [mix(palette.metalLight, 0.5), mix(palette.metal, 0.6), mix(palette.metalDark, 0.42)];
  }

  Paint _shade(Rect rect, {required bool upright, required bool painted}) {
    final [light, mid, dark] = _tones(painted);
    return Paint()
      ..shader = ui.Gradient.linear(
        upright ? rect.centerLeft : rect.topCenter,
        upright ? rect.centerRight : rect.bottomCenter,
        [mid, light, mid, dark],
        const [0, 0.28, 0.6, 1],
      );
  }

  /// A round part lying down, or standing when [upright].
  void cylinder(Rect rect, {double radius = 3, bool upright = false, bool painted = false}) {
    final shape = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    canvas
      ..drawRRect(shape, _shade(rect, upright: upright, painted: painted))
      ..drawRRect(shape, _stroke);
  }

  void shape(Path path, {bool painted = false}) {
    canvas
      ..drawPath(path, _shade(path.getBounds(), upright: false, painted: painted))
      ..drawPath(path, _stroke);
  }

  /// A flat steel part: base frames, feet and brackets.
  void plate(Rect rect, {double radius = 1.5}) {
    final shape = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    canvas
      ..drawRRect(shape, Paint()..color = palette.metalDark)
      ..drawRRect(shape, _stroke);
    canvas.drawLine(
      rect.topLeft + const Offset(2, 1.2),
      rect.topRight + const Offset(-2, 1.2),
      Paint()
        ..color = palette.metal
        ..strokeWidth = 1,
    );
  }

  /// Cooling fins or stage joints: evenly spaced grooves inside [rect].
  void grooves(Rect rect, int count, {bool upright = false}) {
    final dark =
        Paint()
          ..color = palette.outline.withValues(alpha: 0.45)
          ..strokeWidth = 1;
    final light =
        Paint()
          ..color = palette.metalLight.withValues(alpha: 0.28)
          ..strokeWidth = 0.8;
    for (var i = 1; i <= count; i += 1) {
      final share = i / (count + 1);
      final (a, b) =
          upright
              ? (
                Offset(rect.left + rect.width * share, rect.top),
                Offset(rect.left + rect.width * share, rect.bottom),
              )
              : (
                Offset(rect.left, rect.top + rect.height * share),
                Offset(rect.right, rect.top + rect.height * share),
              );
      final shift = upright ? const Offset(1, 0) : const Offset(0, 1);
      canvas
        ..drawLine(a, b, dark)
        ..drawLine(a + shift, b + shift, light);
    }
  }

  void disc(Offset center, double radius, {bool painted = false}) {
    final [light, mid, dark] = _tones(painted);
    canvas
      ..drawCircle(
        center,
        radius,
        Paint()
          ..shader = ui.Gradient.radial(
            center - Offset(radius * 0.35, radius * 0.4),
            radius * 1.5,
            [light, mid, dark],
            const [0, 0.5, 1],
          ),
      )
      ..drawCircle(center, radius, _stroke);
  }

  void bolts(Offset center, double radius, int count) {
    for (var i = 0; i < count; i += 1) {
      final angle = 2 * math.pi * (i + 0.5) / count;
      canvas.drawCircle(
        center + Offset(math.cos(angle), math.sin(angle)) * radius,
        1.3,
        Paint()..color = palette.outline.withValues(alpha: 0.75),
      );
    }
  }

  /// A cutaway showing the impeller. [turn] is its position, 0 to 1. It is
  /// lit only while running feedback is arriving.
  void impeller(Offset center, double radius, double turn, {required bool lit}) {
    canvas
      ..drawCircle(
        center,
        radius,
        Paint()..color = palette.isDark ? palette.background : palette.outline,
      )
      ..drawCircle(center, radius, _stroke);
    final vane =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = radius * 0.17
          ..color = lit ? palette.running : palette.metalLight;
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..rotate(2 * math.pi * turn);
    for (var i = 0; i < 6; i += 1) {
      canvas
        ..drawPath(
          Path()
            ..moveTo(radius * 0.26, 0)
            ..quadraticBezierTo(radius * 0.62, radius * 0.06, radius * 0.76, radius * 0.44),
          vane,
        )
        ..rotate(math.pi / 3);
    }
    canvas.restore();
    disc(center, radius * 0.24);
  }

  void pipe(List<Offset> points, double width) {
    final path = Path()..addPolygon(points, false);
    Paint line(Color color, double w) =>
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = w
          ..color = color;
    canvas
      ..drawPath(path, line(palette.outline, width + 2))
      ..drawPath(path, line(palette.metal, width))
      ..drawPath(path, line(palette.metalLight.withValues(alpha: 0.5), width * 0.3));
  }

  /// A soft shadow that stands the machine on the floor.
  void floor(double left, double right, double y) => canvas.drawOval(
    Rect.fromLTRB(left, y - 3, right, y + 5),
    Paint()
      ..color = palette.shadow
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
  );
}
