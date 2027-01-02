import 'package:flutter/material.dart';

import '../../core/theme/palette.dart';

/// A label with its value, separated from the next by a thin line.
class DetailRow extends StatelessWidget {
  const DetailRow(this.label, this.value, {super.key, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 11),
    decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.palette.border))),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(color: color ?? context.palette.textSecondary, fontSize: 15),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(value, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 15)),
        ),
      ],
    ),
  );
}
