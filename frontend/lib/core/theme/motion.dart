import 'package:flutter/widgets.dart';

/// Movement either answers a person or reports real running feedback.
abstract final class Motion {
  /// Hover, selection, page changes.
  static const quick = Duration(milliseconds: 180);

  /// Sidebar, side panel and changing readings.
  static const settle = Duration(milliseconds: 260);

  /// One turn of an impeller.
  static const turn = Duration(milliseconds: 1600);

  static const curve = Curves.easeOutCubic;

  /// True when the user's system asks for less movement.
  static bool reduced(BuildContext context) => MediaQuery.disableAnimationsOf(context);

  static Duration of(BuildContext context, Duration duration) =>
      reduced(context) ? Duration.zero : duration;
}
