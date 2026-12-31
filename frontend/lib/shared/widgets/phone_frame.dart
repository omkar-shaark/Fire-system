import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';

/// Keeps the whole app, sheets and dialogs included, at phone width. On a
/// computer or tablet it stands in the middle of the window.
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    if (media.size.width <= Tokens.phoneWidth) return child;
    return ColoredBox(
      color: Tokens.border,
      child: Center(
        child: SizedBox(
          width: Tokens.phoneWidth,
          child: ClipRect(
            child: MediaQuery(
              data: media.copyWith(size: Size(Tokens.phoneWidth, media.size.height)),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
