import 'package:flutter/material.dart';

import '../shared/brand_mark.dart';
import '../shared/impeller_backdrop.dart';
import '../shared/theme.dart';

/// Sign-in on a phone: the brand on top, the form below.
class MobileLogin extends StatelessWidget {
  const MobileLogin({super.key, required this.form});

  final Widget form;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ColoredBox(
            color: Tones.bandNormal,
            child: ImpellerBackdrop(
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(24, 52, 24, 36),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      BrandMark(size: 52),
                      SizedBox(height: 20),
                      Text(
                        'SAARK Fire',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 36,
                          height: 1.1,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Your fire pumps, live on your phone.',
                        style: TextStyle(color: Colors.white, fontSize: 18),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                child: form,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
