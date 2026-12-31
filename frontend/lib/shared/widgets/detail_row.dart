import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';

/// A label with its value, separated from the next by a thin line.
class DetailRow extends StatelessWidget {
  const DetailRow(this.label, this.value, {super.key, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 9),
    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Tokens.border))),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(color: color ?? Tokens.textSecondary, fontSize: 14.5),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14.5),
          ),
        ),
      ],
    ),
  );
}
