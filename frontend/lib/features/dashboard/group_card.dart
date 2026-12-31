import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/labels.dart';
import '../../core/theme/tokens.dart';
import '../../shared/models/dashboard.dart';
import '../../shared/models/enums.dart';
import '../../shared/widgets/panel.dart';
import '../equipment/equipment_sheet.dart';
import '../equipment/equipment_symbol.dart';
import 'live_dashboard.dart';

/// One system: its readings, then one line for each piece of equipment. The
/// contents come entirely from the site's database configuration.
class GroupCard extends ConsumerWidget {
  const GroupCard({super.key, required this.group});

  final EquipmentGroup group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clock = ref.watch(siteClockProvider);
    final (icon, accent) = groupStyle(group.type);
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(
              children: [
                Icon(icon, color: accent, size: 24),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    group.name,
                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                  ),
                ),
                if (group.activeFaults > 0)
                  Text(
                    group.activeFaults == 1 ? '1 fault' : '${group.activeFaults} faults',
                    style: const TextStyle(
                      color: Tokens.fault,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
          for (var start = 0; start < group.sensors.length; start += 2)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: _Reading(sensor: group.sensors[start], clock: clock)),
                    if (start + 1 < group.sensors.length) ...[
                      const SizedBox(width: 12),
                      Expanded(child: _Reading(sensor: group.sensors[start + 1], clock: clock)),
                    ],
                  ],
                ),
              ),
            ),
          for (final item in group.equipment) ...[
            const Divider(height: 1, color: Tokens.border),
            _EquipmentRow(equipment: item, clock: clock),
          ],
        ],
      ),
    );
  }
}

class _Reading extends StatelessWidget {
  const _Reading({required this.sensor, required this.clock});

  final Sensor sensor;
  final SiteClock clock;

  /// "Hydrant Upper Zone Pressure" is simply "Upper zone" inside its card.
  String get _label {
    final name = sensor.name.toLowerCase();
    if (name.contains('upper')) return 'Upper zone';
    if (name.contains('lower')) return 'Lower zone';
    if (sensor.metric == MetricType.voltage) return 'Battery';
    return sensor.name;
  }

  @override
  Widget build(BuildContext context) {
    final value = sensor.value;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: Tokens.surfaceSecondary,
        borderRadius: BorderRadius.circular(Tokens.radiusSmall),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_label, style: const TextStyle(color: Tokens.textSecondary, fontSize: 15)),
          Text(
            formatValue(value, sensor.unit),
            style: const TextStyle(
              fontSize: 25,
              height: 1.25,
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          if (value == null)
            Text(
              sensor.lastValidValue == null
                  ? qualityLabel(sensor.quality)
                  : '${qualityLabel(sensor.quality)}. Was '
                        '${formatValue(sensor.lastValidValue, sensor.unit)} at '
                        '${clock.format(sensor.lastValidAt, 'HH:mm, d MMM')}',
              style: const TextStyle(color: Tokens.warning, fontSize: 14, height: 1.3),
            ),
        ],
      ),
    );
  }
}

class _EquipmentRow extends StatelessWidget {
  const _EquipmentRow({required this.equipment, required this.clock});

  final Equipment equipment;
  final SiteClock clock;

  @override
  Widget build(BuildContext context) {
    final current = equipment.current;
    final last = equipment.lastKnown;
    final faults = [
      if (equipment.hasOpenTrip)
        current.trip == SignalState.active ? 'Tripped' : 'Trip reported, not confirmed',
      for (final fault in equipment.activeFaults)
        if (fault.type != FaultType.pumpTrip) faultLabel(fault.type),
    ];
    return InkWell(
      onTap: () => showEquipmentSheet(context, equipment.id),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
        child: Row(
          children: [
            EquipmentSymbol(equipment: equipment),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    equipment.name,
                    style: const TextStyle(
                      fontSize: 17,
                      height: 1.25,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    'Mode: ${modeLabel(current.mode)}',
                    style: const TextStyle(color: Tokens.textSecondary, fontSize: 15),
                  ),
                  if (equipment.isStale && last != null)
                    Text(
                      'Was ${modeLabel(last.mode)}, ${runningLabel(last.running)} at '
                      '${clock.format(equipment.sourceTimestamp, 'HH:mm, d MMM')}',
                      style: const TextStyle(color: Tokens.textSecondary, fontSize: 14),
                    ),
                  for (final fault in faults.toSet())
                    Row(
                      children: [
                        const Icon(Icons.warning_amber_rounded, size: 18, color: Tokens.fault),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            fault,
                            style: const TextStyle(
                              color: Tokens.fault,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              runningLabel(current.running),
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: runningColor(current.running),
              ),
            ),
            const Icon(Icons.chevron_right, color: Tokens.textSecondary),
          ],
        ),
      ),
    );
  }
}
