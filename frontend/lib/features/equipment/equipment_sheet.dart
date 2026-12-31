import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/labels.dart';
import '../../core/network/providers.dart';
import '../../core/theme/tokens.dart';
import '../../shared/models/dashboard.dart';
import '../../shared/models/enums.dart';
import '../../shared/models/history.dart';
import '../../shared/models/json.dart';
import '../../shared/widgets/detail_row.dart';
import '../../shared/widgets/state_views.dart';
import '../dashboard/live_dashboard.dart';
import 'equipment_symbol.dart';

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

Future<void> showEquipmentSheet(BuildContext context, String equipmentId) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Tokens.surface,
      constraints: BoxConstraints(
        maxWidth: Tokens.phoneWidth,
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      builder: (_) => EquipmentSheet(equipmentId: equipmentId),
    );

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
    final current = equipment.current;
    final last = equipment.lastKnown;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              EquipmentSymbol(equipment: equipment, size: 64),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      equipment.name,
                      style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      runningLabel(current.running),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: runningColor(current.running),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          DetailRow('Mode', modeLabel(current.mode)),
          DetailRow(
            'Trip',
            switch (current.trip) {
              _ when equipment.hasOpenTrip && current.trip != SignalState.active =>
                'Reported, not confirmed',
              SignalState.active => 'Tripped',
              SignalState.inactive => 'No trip',
              SignalState.unsupported => 'Not supported',
              SignalState.unknown => 'Unknown',
            },
            color: equipment.hasOpenTrip ? Tokens.fault : null,
          ),
          for (final signal in equipment.faultSignals)
            DetailRow(
              faultLabel(signal.type),
              signalLabel(signal.state),
              color: signal.state == SignalState.active ? Tokens.fault : null,
            ),
          for (final sensor in view!.allSensors)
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
              style: const TextStyle(color: Tokens.textSecondary),
            ),
            AsyncValue(hasValue: true, :final value?) when value.isEmpty => const Text(
              'No events yet.',
              style: TextStyle(color: Tokens.textSecondary),
            ),
            AsyncValue(hasValue: true, :final value?) => Column(
              children: [
                for (final event in value.take(5))
                  DetailRow(
                    [
                      eventLabel(event.type),
                      if (eventDetail(event) case final detail?) detail,
                    ].join(': '),
                    clock.format(event.occurredAt, 'd MMM, HH:mm'),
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
