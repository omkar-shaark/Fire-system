import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/labels.dart';
import '../../core/network/providers.dart';
import '../../core/theme/layout.dart';
import '../../core/theme/motion.dart';
import '../../core/theme/palette.dart';
import '../../shared/models/enums.dart';
import '../../shared/models/history.dart';
import '../../shared/models/json.dart';
import '../../shared/widgets/detail_row.dart';
import '../../shared/widgets/panel.dart';
import '../../shared/widgets/state_views.dart';
import '../../shared/widgets/status_chip.dart';
import '../dashboard/live_dashboard.dart';
import '../history/event_entry.dart';
import 'equipment_illustration.dart';

final _recentEventsProvider = FutureProvider.autoDispose.family<List<EventRecord>, String>((
  ref,
  equipmentId,
) async {
  // Load again whenever this item's reported state changes.
  ref.watch(
    liveDashboardProvider.select((live) {
      final item = live.snapshot?.allEquipment.where((e) => e.id == equipmentId).firstOrNull;
      return (item?.current.running, item?.current.mode, item?.activeFaults.length);
    }),
  );
  final json = await ref.watch(apiClientProvider).get('equipment/$equipmentId');
  // The detail endpoint omits the source, which is this equipment itself.
  return readList(json['recentEvents'], EventRecord.fromJson);
}, retry: (_, _) => null);

/// From the bottom on phones, and as a panel at the side on larger screens so
/// that the dashboard stays in view.
Future<void> showEquipmentSheet(BuildContext context, String equipmentId) {
  if (AppLayout.of(context).isCompact) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.palette.surface,
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.88),
      builder: (_) => EquipmentSheet(equipmentId: equipmentId),
    );
  }
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close details',
    barrierColor: Colors.black45,
    transitionDuration: Motion.of(context, Motion.quick),
    transitionBuilder:
        (_, animation, _, child) => SlideTransition(
          position: Tween(
            begin: const Offset(1, 0),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
          child: child,
        ),
    pageBuilder:
        (context, _, _) => Align(
          alignment: Alignment.centerRight,
          child: Material(
            color: context.palette.surface,
            shape: Border(left: BorderSide(color: context.palette.border)),
            child: SizedBox(
              width: 440,
              height: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                    child: PanelTitle(
                      'Equipment details',
                      trailing: IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ),
                  ),
                  Expanded(child: EquipmentSheet(equipmentId: equipmentId)),
                ],
              ),
            ),
          ),
        ),
  );
}

/// Everything known about one item. View only, and kept current while open.
class EquipmentSheet extends ConsumerWidget {
  const EquipmentSheet({super.key, required this.equipmentId});

  final String equipmentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(liveDashboardProvider).view;
    final clock = ref.watch(siteClockProvider);
    final equipment = view?.allEquipment.where((item) => item.id == equipmentId).firstOrNull;
    if (equipment == null) {
      return const MessageView(
        icon: Icons.search_off,
        title: 'This equipment is no longer available',
      );
    }
    final events = ref.watch(_recentEventsProvider(equipmentId));
    final p = context.palette;
    final state = equipmentState(equipment, p);
    final type =
        view!.groups
            .firstWhere((group) => group.equipment.any((item) => item.id == equipmentId))
            .type;
    final current = equipment.current;
    final last = equipment.lastKnown;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          LayoutBuilder(
            builder:
                (context, box) => EquipmentIllustration(
                  equipment: equipment,
                  color: p.system(type),
                  width: box.maxWidth,
                  height: 196,
                ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  equipment.name,
                  style: const TextStyle(fontSize: 20, height: 1.3, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 12),
              StatusChip(label: state.label, color: state.color, icon: state.icon),
            ],
          ),
          const SizedBox(height: 14),
          DetailRow('Mode', modeLabel(current.mode)),
          DetailRow('Trip', switch (current.trip) {
            _ when equipment.hasOpenTrip && current.trip != SignalState.active =>
              'Reported, not confirmed',
            SignalState.active => 'Tripped',
            SignalState.inactive => 'No trip',
            SignalState.unsupported => 'Not supported',
            SignalState.unknown => 'Unknown',
          }, color: equipment.hasOpenTrip ? context.palette.criticalText : null),
          for (final signal in equipment.faultSignals)
            DetailRow(
              faultLabel(signal.type),
              signalLabel(signal.state),
              color: signal.state == SignalState.active ? context.palette.criticalText : null,
            ),
          for (final sensor in view.allSensors)
            if (sensor.equipmentId == equipmentId)
              DetailRow(
                sensor.name,
                sensor.value != null
                    ? formatValue(sensor.value, sensor.unit)
                    : '$emDash  ${qualityLabel(sensor.quality)}',
              ),
          if (equipment.isStale && last != null)
            DetailRow('Last known', '${modeLabel(last.mode)}, ${runningLabel(last.running)}'),
          DetailRow('Last reported', clock.format(equipment.sourceTimestamp)),
          DetailRow('Controller', connectivityLabel(equipment.connectivity)),
          const Padding(
            padding: EdgeInsets.only(top: 22, bottom: 4),
            child: Text(
              'Recent events',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
          ),
          switch (events) {
            AsyncValue(hasError: true, :final error) => Text(
              '$error',
              style: TextStyle(color: context.palette.textSecondary),
            ),
            AsyncValue(hasValue: true, :final value?) when value.isEmpty => Text(
              'No events yet.',
              style: TextStyle(color: context.palette.textSecondary),
            ),
            AsyncValue(hasValue: true, :final value?) => Column(
              children: [
                for (final (index, event) in value.take(5).indexed)
                  EventEntry(
                    event: event,
                    time: clock.format(event.occurredAt, 'd MMM, HH:mm'),
                    first: index == 0,
                    last: index == value.take(5).length - 1,
                  ),
              ],
            ),
            _ => const LoadingView(),
          },
        ],
      ),
    );
  }
}
