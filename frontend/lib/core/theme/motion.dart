import 'package:flutter/widgets.dart';

/// Only two things move: the symbol of equipment that reports running, and
/// screens that answer a tap.
abstract final class Motion {
  static const quick = Duration(milliseconds: 180);

  /// One turn of the running symbol.
  static const turn = Duration(seconds: 2);

  /// True when the user's system asks for less movement.
  static bool reduced(BuildContext context) => MediaQuery.disableAnimationsOf(context);

  static Duration of(BuildContext context, Duration duration) =>
      reduced(context) ? Duration.zero : duration;
}
