import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 32});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: Tokens.surfaceElevated,
      borderRadius: BorderRadius.circular(size * 0.25),
      border: Border.all(color: Tokens.accent.withValues(alpha: 0.5)),
    ),
    child: Icon(Icons.shield_outlined, size: size * 0.62, color: Tokens.accent),
  );
}
