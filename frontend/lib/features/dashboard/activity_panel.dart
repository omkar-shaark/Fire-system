import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/providers.dart';
import '../../core/theme/palette.dart';
import '../../shared/models/history.dart';
import '../../shared/models/json.dart';
import '../../shared/widgets/panel.dart';
import '../../shared/widgets/skeleton.dart';
import '../../shared/widgets/state_views.dart';
import '../auth/auth_controller.dart';
import '../history/event_entry.dart';
import 'live_dashboard.dart';

final _latestEventsProvider = FutureProvider.autoDispose<List<EventRecord>>((ref) async {
  final site = ref.watch(currentSiteProvider);
  // Load again whenever anything that produces an event has changed.
  ref.watch(
    liveDashboardProvider.select((live) {
      final snapshot = live.snapshot;
      if (snapshot == null) return '';
      return [
        snapshot.connectivity.name,
        snapshot.activeFaultCount,
        for (final item in snapshot.allEquipment)
          '${item.current.running.name}${item.current.mode.name}${item.current.trip.name}',
      ].join();
    }),
  );
  final json = await ref.watch(apiClientProvider).get('sites/${site!.id}/events');
  return readList(json['data'], EventRecord.fromJson);
}, retry: (_, _) => null);

/// The newest entries of the event history.
class ActivityPanel extends ConsumerWidget {
  const ActivityPanel({super.key});

  static const _shown = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clock = ref.watch(siteClockProvider);
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PanelTitle(
            'Latest activity',
            trailing: TextButton(
              onPressed: () => context.go('/history?tab=events'),
              child: const Text('View all history'),
            ),
          ),
          const SizedBox(height: 6),
          switch (ref.watch(_latestEventsProvider)) {
            AsyncValue(hasValue: true, :final value?) when value.isEmpty => Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Nothing has been recorded yet.',
                style: TextStyle(color: context.palette.textSecondary),
              ),
            ),
            AsyncValue(hasValue: true, :final value?) => Column(
              children: [
                for (final (index, event) in value.take(_shown).indexed)
                  EventEntry(
                    event: event,
                    time: clock.format(event.occurredAt, 'd MMM, HH:mm'),
                    first: index == 0,
                    last: index == value.take(_shown).length - 1,
                  ),
              ],
            ),
            AsyncValue(hasError: true, :final error) => MessageView.error(
              message: '$error',
              onRetry: () => ref.invalidate(_latestEventsProvider),
            ),
            _ => SkeletonPulse(
              label: 'Loading activity',
              child: Column(
                children: [
                  for (var i = 0; i < _shown; i += 1)
                    const Padding(
                      padding: EdgeInsets.fromLTRB(0, 10, 8, 10),
                      child: Row(
                        children: [
                          Bone(width: 30, height: 30, radius: 15),
                          SizedBox(width: 14),
                          Expanded(child: Bone(height: 30)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          },
        ],
      ),
    );
  }
}
