import 'package:flutter/material.dart';

import '../../core/constants/labels.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../shared/models/history.dart';
import '../../shared/widgets/status_chip.dart';

/// One event on the line that connects it with those before and after.
class EventEntry extends StatelessWidget {
  const EventEntry({
    super.key,
    required this.event,
    required this.time,
    required this.first,
    required this.last,
  });

  final EventRecord event;
  final String time;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (icon, color) = eventStyle(event.type, p);
    final fault = isFaultEvent(event.type);
    final detail = eventDetail(event);
    final change = eventChange(event);
    final quiet = TextStyle(color: p.textSecondary, fontSize: 13, height: 1.35);
    Widget rail(bool hidden) =>
        Container(width: 1.5, color: hidden ? Colors.transparent : p.border);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 30,
            child: Column(
              children: [
                SizedBox(height: 9, child: rail(first)),
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: fault ? Palette.alarm : color.withValues(alpha: 0.13),
                    border: Border.all(color: fault ? Palette.alarm : color.withValues(alpha: 0.3)),
                  ),
                  child: Icon(icon, size: 17, color: fault ? Palette.onAlarm : color),
                ),
                Expanded(child: rail(last)),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 7, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          eventLabel(event.type),
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.35,
                            fontWeight: FontWeight.w600,
                            color: fault ? p.criticalText : p.text,
                          ),
                        ),
                      ),
                      if (fault) ...[
                        const SizedBox(width: 8),
                        StatusChip(label: 'Fault', color: p.criticalText),
                      ],
                    ],
                  ),
                  if (event.source.isNotEmpty || detail != null)
                    Text(
                      [
                        if (event.source.isNotEmpty) event.source,
                        if (detail != null) detail,
                      ].join(': '),
                      style: quiet,
                    ),
                  if (change case (final before, final after))
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(child: Text(before, style: quiet)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          child: Icon(
                            Icons.arrow_forward_rounded,
                            size: 13,
                            color: p.textSecondary,
                            semanticLabel: 'to',
                          ),
                        ),
                        Flexible(
                          child: Text(
                            after,
                            style: quiet.copyWith(color: p.text, fontWeight: FontWeight.w500),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 9, 8, 0),
            child: Text(time, style: quiet.copyWith(fontSize: 12.5, fontFeatures: tabular)),
          ),
        ],
      ),
    );
  }
}
