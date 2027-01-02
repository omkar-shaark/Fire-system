import 'package:flutter/material.dart';

import '../../core/theme/layout.dart';
import '../../core/theme/palette.dart';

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
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<T?>(
        value: options.containsKey(value) ? value : null,
        isExpanded: true,
        isDense: true,
        dropdownColor: context.palette.surfaceRaised,
        borderRadius: BorderRadius.circular(Palette.radiusSmall),
        style: TextStyle(fontFamily: 'Inter', fontSize: 15, color: context.palette.text),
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

/// Every filter of a page in one line, or in two on phones.
class FilterBar extends StatelessWidget {
  const FilterBar({super.key, required this.leading, required this.filters, this.trailing});

  final Widget leading;
  final List<Widget> filters;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    if (AppLayout.of(context).isCompact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Align(alignment: Alignment.centerLeft, child: leading)),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (final (index, filter) in filters.indexed) ...[
                if (index > 0) const SizedBox(width: 12),
                Expanded(child: filter),
              ],
            ],
          ),
        ],
      );
    }
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              leading,
              for (final filter in filters) ...[
                const SizedBox(width: 12),
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 260),
                    child: filter,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}
