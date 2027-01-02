import 'package:flutter/material.dart';

import '../shared/brand_mark.dart';
import '../shared/impeller_backdrop.dart';
import '../shared/theme.dart';

/// Sign-in on a computer: the brand on the left, the form on the right.
class DesktopLogin extends StatelessWidget {
  const DesktopLogin({super.key, required this.form});

  final Widget form;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Expanded(
          flex: 5,
          child: ColoredBox(
            color: Tones.bandNormal,
            child: ImpellerBackdrop(
              child: Padding(
                padding: EdgeInsets.all(56),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BrandMark(size: 64),
                    SizedBox(height: 28),
                    Text(
                      'SAARK Fire',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 56,
                        height: 1.1,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 10),
                    Text(
                      'Every pump, pressure and fault on one screen.',
                      style: TextStyle(color: Colors.white, fontSize: 21),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Expanded(
          flex: 4,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(40),
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 400), child: form),
            ),
          ),
        ),
      ],
    ),
  );
}
