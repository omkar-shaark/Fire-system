import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/palette.dart';

/// Opens the range picker. Dates are calendar days at the site.
Future<DateTimeRange?> pickDateRange(
  BuildContext context, {
  required DateTime today,
  DateTimeRange? current,
}) => showDateRangePicker(
  context: context,
  firstDate: DateTime(today.year - 1, today.month, today.day + 1),
  lastDate: DateTime(today.year, today.month, today.day),
  initialDateRange: current,
  builder:
      (context, child) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440, maxHeight: 640),
          child: child,
        ),
      ),
);

String formatRange(DateTimeRange range) {
  final format = DateFormat('d MMM yyyy');
  return '${format.format(range.start)} – ${format.format(range.end)}';
}

/// "Any date" button that becomes a clearable range once one is chosen.
class DateRangeFilter extends StatelessWidget {
  const DateRangeFilter({
    super.key,
    required this.range,
    required this.today,
    required this.onChanged,
  });

  final DateTimeRange? range;
  final DateTime today;
  final ValueChanged<DateTimeRange?> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      OutlinedButton.icon(
        onPressed: () async {
          final picked = await pickDateRange(context, today: today, current: range);
          if (picked != null) onChanged(picked);
        },
        icon: const Icon(Icons.date_range_outlined, size: 18),
        label: Text(range == null ? 'Any date' : formatRange(range!)),
      ),
      if (range != null)
        IconButton(
          tooltip: 'Clear dates',
          onPressed: () => onChanged(null),
          icon: Icon(Icons.close, size: 18, color: context.palette.textSecondary),
        ),
    ],
  );
}
