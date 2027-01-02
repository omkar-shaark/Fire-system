import 'package:flutter/material.dart';

import '../../core/constants/labels.dart';
import '../../core/theme/layout.dart';
import '../../core/theme/palette.dart';
import '../../shared/models/dashboard.dart';
import '../../shared/models/enums.dart';
import '../../shared/widgets/instrument.dart';
import '../../shared/widgets/panel.dart';
import '../../shared/widgets/status_chip.dart';
import '../equipment/equipment_illustration.dart';
import '../equipment/equipment_sheet.dart';
import '../equipment/illustrations/system_emblem.dart';

/// One fire system: its instruments beside drawings of its equipment, upper
/// zone above lower zone as in the building. The contents come entirely from
/// the site's configuration in the database.
class SystemPanel extends StatelessWidget {
  const SystemPanel({super.key, required this.group, required this.clock, this.fill = false});

  final EquipmentGroup group;
  final SiteClock clock;

  /// Stretch to the height of the panel beside it.
  final bool fill;

  String get _summary {
    final items = group.equipment;
    bool all(RunningFeedback state) => items.every((item) => item.current.running == state);
    if (items.isEmpty) return 'No equipment configured';
    if (all(RunningFeedback.unknown)) return 'Current state not known';
    final running = items.where((item) => item.current.running == RunningFeedback.running).length;
    return '$running of ${items.length} running';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final compact = AppLayout.of(context).isCompact;
    final color = p.system(group.type);
    final faults = group.activeFaults;
    final single = group.equipment.length == 1;
    final equipment = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, item) in group.equipment.indexed) ...[
          if (index > 0) const Divider(),
          if (fill || (!compact && group.sensors.isNotEmpty))
            Expanded(child: _EquipmentRow(item: item, color: color, clock: clock, large: single))
          else
            _EquipmentRow(item: item, color: color, clock: clock, large: single && !compact),
        ],
      ],
    );
    return Panel(
      padding: EdgeInsets.zero,
      hoverable: true,
      borderColor: faults > 0 ? p.critical : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(14, 8, 16, 8),
            // The system's color washes in from its emblem and is gone by the
            // middle of the panel.
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [color.withValues(alpha: 0.10), color.withValues(alpha: 0)],
                stops: const [0, 0.6],
              ),
            ),
            child: PanelTitle(
              group.name,
              subtitle: _summary,
              leading: SystemEmblem(type: group.type),
              trailing:
                  faults == 0
                      ? null
                      : StatusChip(
                        label: faults == 1 ? '1 fault' : '$faults faults',
                        icon: Icons.warning_amber_rounded,
                        color: p.criticalText,
                        alarm: true,
                      ),
            ),
          ),
          const Divider(),
          if (group.sensors.isEmpty)
            fill ? Expanded(child: equipment) : equipment
          else if (compact) ...[
            _Instruments(sensors: group.sensors, color: color, clock: clock, sideBySide: true),
            const Divider(),
            equipment,
          ] else
            _stretch(
              Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 184,
                    child: _Instruments(sensors: group.sensors, color: color, clock: clock),
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(child: equipment),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _stretch(Widget row) => fill ? Expanded(child: row) : IntrinsicHeight(child: row);
}

class _Instruments extends StatelessWidget {
  const _Instruments({
    required this.sensors,
    required this.color,
    required this.clock,
    this.sideBySide = false,
  });

  final List<Sensor> sensors;
  final Color color;
  final SiteClock clock;
  final bool sideBySide;

  @override
  Widget build(BuildContext context) {
    final instruments = [
      for (final sensor in sensors)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
          child: Instrument(sensor: sensor, color: color, clock: clock),
        ),
    ];
    return ColoredBox(
      color: context.palette.surfaceSecondary.withValues(alpha: 0.6),
      child:
          sideBySide
              ? SplitRow(columns: instruments.length.clamp(1, 2), gap: 0, children: instruments)
              : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, instrument) in instruments.indexed) ...[
                    if (index > 0) const Divider(),
                    // Equal shares keep each zone level with a pump beside it.
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [instrument],
                      ),
                    ),
                  ],
                ],
              ),
    );
  }
}

class _EquipmentRow extends StatelessWidget {
  const _EquipmentRow({
    required this.item,
    required this.color,
    required this.clock,
    required this.large,
  });

  final Equipment item;
  final Color color;
  final SiteClock clock;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final state = equipmentState(item, p);
    final last = item.lastKnown;
    final faults = equipmentFaults(item);
    final secondary = TextStyle(color: p.textSecondary, fontSize: 13, height: 1.35);
    return InkWell(
      onTap: () => showEquipmentSheet(context, item.id),
      child: Ink(
        color: faults.isEmpty ? null : p.critical.withValues(alpha: 0.08),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 9, 8, 9),
          child: Row(
            children: [
              EquipmentIllustration(
                equipment: item,
                color: color,
                width: large ? 138 : 112,
                height: large ? 92 : 76,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: const TextStyle(
                        fontSize: 15,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StatusChip(label: state.label, color: state.color, icon: state.icon),
                        Text(
                          'Mode: ${modeLabel(item.current.mode)}',
                          style: secondary.copyWith(
                            // Out of automatic, a pump may not start by itself.
                            color: switch (item.current.mode) {
                              OperatingMode.manual || OperatingMode.off => p.warning,
                              _ => null,
                            },
                          ),
                        ),
                      ],
                    ),
                    if (item.isStale && last != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Was ${modeLabel(last.mode)}, ${runningLabel(last.running)} at '
                          '${clock.format(item.sourceTimestamp, 'HH:mm, d MMM')}',
                          style: secondary,
                        ),
                      ),
                    for (final fault in faults)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(
                          children: [
                            Icon(Icons.warning_amber_rounded, size: 16, color: p.criticalText),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                fault,
                                style: TextStyle(
                                  color: p.criticalText,
                                  fontSize: 13.5,
                                  height: 1.3,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: p.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
