import 'package:flutter/material.dart';

/// The SAARK Fire design tokens. Widgets take every color from here.
///
/// A daylight theme. Every state and system color has at least 4.5:1 contrast
/// on white, so it can be used for text as well as for drawings.
abstract final class Tokens {
  static const background = Color(0xFFEAF0F6);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceSecondary = Color(0xFFF3F7FB);
  static const surfaceElevated = Color(0xFFE3EBF3);
  static const border = Color(0xFFD0DCE7);
  static const text = Color(0xFF13283D);
  static const textSecondary = Color(0xFF52677D);
  static const accent = Color(0xFF0B6BB5);

  /// The header band.
  static const brand = Color(0xFF0F5C97);

  /// Text and icons on a solid state or brand color.
  static const onStrong = Color(0xFFFFFFFF);
  static const shadow = Color(0x2613283D);

  static const hydrant = Color(0xFF0B6BB5);
  static const sprinkler = Color(0xFF0E7C86);
  static const terrace = Color(0xFFA35F00);
  static const diesel = Color(0xFFBF4710);

  static const running = Color(0xFF0B8054);
  static const stopped = Color(0xFF586C81);
  static const fault = Color(0xFFC9252F);
  static const warning = Color(0xFF955700);
  static const offline = Color(0xFF5F7286);

  static const radius = 12.0;
  static const radiusSmall = 8.0;

  /// The app is designed for phones. Wider screens show it at this width.
  static const phoneWidth = 480.0;
}
