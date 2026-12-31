import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';

/// A labelled dropdown whose first entry means "no filter".
class FilterDropdown<T> extends StatelessWidget {
  const FilterDropdown({
    super.key,
    required this.label,
    required this.allLabel,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final String allLabel;
  final T? value;
  final Map<T, String> options;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) => InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T?>(
          value: options.containsKey(value) ? value : null,
          isExpanded: true,
          dropdownColor: Tokens.surfaceElevated,
          borderRadius: BorderRadius.circular(Tokens.radiusSmall),
          style: const TextStyle(fontFamily: 'Barlow', fontSize: 15, color: Tokens.text),
          items: [
            DropdownMenuItem<T?>(value: null, child: Text(allLabel)),
            for (final option in options.entries)
              DropdownMenuItem<T?>(
                value: option.key,
                child: Text(option.value, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: onChanged,
        ),
      ),
    );
}
