import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/labels.dart';
import '../../core/network/providers.dart';
import '../../core/theme/palette.dart';
import '../../shared/models/dashboard.dart';
import '../../shared/models/enums.dart';
import '../../shared/models/history.dart';
import '../../shared/models/json.dart';
import '../../shared/widgets/date_range_filter.dart';
import '../../shared/widgets/filter_dropdown.dart';
import '../../shared/widgets/page_body.dart';
import '../../shared/widgets/pager.dart';
import '../../shared/widgets/panel.dart';
import '../../shared/widgets/state_views.dart';
import '../auth/auth_controller.dart';
import '../dashboard/live_dashboard.dart';
import 'event_entry.dart';

typedef _Query = ({String? equipmentId, EventType? type, DateTimeRange? range, int page});

final _eventsProvider = FutureProvider.autoDispose.family<PageOf<EventRecord>, _Query>((
  ref,
  query,
) async {
  final site = ref.watch(currentSiteProvider);
  final clock = ref.watch(siteClockProvider);
  final range = query.range;
  final json = await ref
      .watch(apiClientProvider)
      .get(
        'sites/${site!.id}/events',
        query: {
          'equipmentId': query.equipmentId,
          'type': query.type == null ? null : wireName(query.type!),
          'from': range == null ? null : clock.startOfDay(range.start).toIso8601String(),
          // The chosen end day is included in full.
          'to':
              range == null
                  ? null
                  : clock.startOfDay(range.end).add(const Duration(days: 1)).toIso8601String(),
          'page': '${query.page}',
        },
      );
  return PageOf.fromJson(json, EventRecord.fromJson);
}, retry: (_, _) => null);

class EventsTab extends ConsumerStatefulWidget {
  const EventsTab({super.key});

  @override
  ConsumerState<EventsTab> createState() => _EventsTabState();
}

class _EventsTabState extends ConsumerState<EventsTab> {
  String? _equipmentId;
  EventType? _type;
  DateTimeRange? _range;
  int _page = 1;

  /// Any filter change starts again from the first page.
  void _filter(VoidCallback change) => setState(() {
    change();
    _page = 1;
  });

  @override
  Widget build(BuildContext context) {
    final clock = ref.watch(siteClockProvider);
    final snapshot = ref.watch(liveDashboardProvider).snapshot;
    final query = (equipmentId: _equipmentId, type: _type, range: _range, page: _page);
    final result = ref.watch(_eventsProvider(query));
    return PageBody(
      children: [
        FilterBar(
          filters: [
            FilterDropdown<String>(
              label: 'Equipment',
              allLabel: 'All equipment',
              value: _equipmentId,
              options: {
                for (final item in snapshot?.allEquipment ?? const <Equipment>[])
                  item.id: item.name,
              },
              onChanged: (id) => _filter(() => _equipmentId = id),
            ),
            FilterDropdown<EventType>(
              label: 'Event',
              allLabel: 'All events',
              value: _type,
              options: {
                for (final type in EventType.values)
                  if (type != EventType.other) type: eventLabel(type),
              },
              onChanged: (type) => _filter(() => _type = type),
            ),
          ],
          leading: DateRangeFilter(
            range: _range,
            today: clock.toSite(DateTime.now()),
            onChanged: (range) => _filter(() => _range = range),
          ),
          trailing: IconButton(
            tooltip: 'Refresh',
            onPressed: () => ref.invalidate(_eventsProvider(query)),
            icon: const Icon(Icons.refresh),
          ),
        ),
        const SizedBox(height: 16),
        switch (result) {
          AsyncValue(hasError: true, :final error) => MessageView.error(
            message: '$error',
            onRetry: () => ref.invalidate(_eventsProvider(query)),
          ),
          AsyncValue(hasValue: true, :final value?) when value.items.isEmpty => const MessageView(
            icon: Icons.event_note_outlined,
            title: 'No events match these filters',
          ),
          AsyncValue(hasValue: true, :final value?) => Column(
            children: [
              Panel(
                padding: EdgeInsets.zero,
                child: EventTimeline(events: value.items, clock: clock),
              ),
              const SizedBox(height: 8),
              Pager(
                page: value.page,
                pageSize: value.pageSize,
                total: value.total,
                onPage: (page) => setState(() => _page = page),
              ),
            ],
          ),
          _ => const LoadingView(label: 'Loading events'),
        },
      ],
    );
  }
}

/// Events on a line through time, under a heading for each day.
class EventTimeline extends StatelessWidget {
  const EventTimeline({super.key, required this.events, required this.clock});

  final List<EventRecord> events;
  final SiteClock clock;

  @override
  Widget build(BuildContext context) {
    String day(EventRecord event) => clock.format(event.occurredAt, 'EEEE, d MMMM yyyy');
    bool starts(int index) => index == 0 || day(events[index]) != day(events[index - 1]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, event) in events.indexed) ...[
          if (starts(index))
            Container(
              color: context.palette.surfaceSecondary,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Text(day(event), style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
          Padding(
            padding: const EdgeInsets.only(left: 20, right: 12),
            child: EventEntry(
              event: event,
              time: clock.format(event.occurredAt, 'HH:mm:ss'),
              first: starts(index),
              last: index == events.length - 1 || starts(index + 1),
            ),
          ),
        ],
      ],
    );
  }
}
