import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/labels.dart';
import '../../core/network/providers.dart';
import '../../core/theme/tokens.dart';
import '../../shared/models/dashboard.dart';
import '../../shared/models/enums.dart';
import '../../shared/models/history.dart';
import '../../shared/models/json.dart';
import '../../shared/widgets/filter_dropdown.dart';
import '../../shared/widgets/page_body.dart';
import '../../shared/widgets/pager.dart';
import '../../shared/widgets/panel.dart';
import '../../shared/widgets/state_views.dart';
import '../../shared/widgets/status_chip.dart';
import '../auth/auth_controller.dart';
import '../dashboard/live_dashboard.dart';
import '../equipment/equipment_sheet.dart';

typedef _Query = ({FaultStatus status, String? groupId, String? equipmentId, int page});

class _FaultsResult {
  const _FaultsResult({required this.page, required this.total, required this.counts});

  final PageOf<FaultRecord> page;
  final int total;

  /// Active faults by scope, adding up to [total].
  final List<({String name, IconData icon, Color color, int active})> counts;
}

final _faultsProvider = FutureProvider.autoDispose.family<_FaultsResult, _Query>((
  ref,
  query,
) async {
  final site = ref.watch(currentSiteProvider);
  // Load again when any fault opens or clears.
  ref.watch(
    liveDashboardProvider.select((live) {
      final snapshot = live.snapshot;
      if (snapshot == null) return '';
      return [
        ...snapshot.siteFaults,
        for (final item in snapshot.allEquipment) ...item.activeFaults,
      ].map((fault) => fault.id).followedBy(['${snapshot.activeFaultCount}']).join();
    }),
  );
  final json = await ref.watch(apiClientProvider).get(
    'sites/${site!.id}/faults',
    query: {
      'status': wireName(query.status),
      'groupId': query.groupId,
      'equipmentId': query.equipmentId,
      'page': '${query.page}',
    },
  );
  final summary = json['activeSummary'] as Json? ?? const {};
  return _FaultsResult(
    page: PageOf.fromJson(json, FaultRecord.fromJson),
    total: readInt(summary['total']),
    counts: [
      ...readList(summary['groups'], (group) {
        final (icon, color) = groupStyle(
          readEnum(GroupType.values, group['type'], GroupType.other),
        );
        return (
          name: group['name'] as String? ?? '',
          icon: icon,
          color: color,
          active: readInt(group['active']),
        );
      }),
      (
        name: 'Site and controllers',
        icon: Icons.router_outlined,
        color: Tokens.accent,
        active: readInt(summary['site']),
      ),
    ],
  );
}, retry: (_, _) => null);

/// Lists faults as reported. There is deliberately no acknowledge or reset.
class FaultsPage extends ConsumerStatefulWidget {
  const FaultsPage({super.key});

  @override
  ConsumerState<FaultsPage> createState() => _FaultsPageState();
}

class _FaultsPageState extends ConsumerState<FaultsPage> {
  _Query _query = (status: FaultStatus.active, groupId: null, equipmentId: null, page: 1);

  @override
  Widget build(BuildContext context) {
    final groups = ref.watch(liveDashboardProvider).snapshot?.groups ?? const <EquipmentGroup>[];
    final clock = ref.watch(siteClockProvider);
    final result = ref.watch(_faultsProvider(_query));
    // Keep the last list on screen while a refresh is on its way.
    final data = result.value;
    final equipment = {
      for (final group in groups)
        if (_query.groupId == null || group.id == _query.groupId)
          for (final item in group.equipment) item.id: item.name,
    };
    return PageBody(
      children: [
        if (data != null) ...[
          _ActiveSummary(result: data),
          const SizedBox(height: 16),
        ],
        SegmentedButton<FaultStatus>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: FaultStatus.active, label: Text('Active')),
                ButtonSegment(value: FaultStatus.cleared, label: Text('Cleared')),
              ],
              selected: {_query.status},
              onSelectionChanged: (selection) => setState(
                () => _query = (
                  status: selection.first,
                  groupId: _query.groupId,
                  equipmentId: _query.equipmentId,
                  page: 1,
                ),
              ),
            ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: FilterDropdown<String>(
              label: 'System',
              allLabel: 'All systems',
              value: _query.groupId,
              options: {for (final group in groups) group.id: group.name},
              onChanged: (id) => setState(
                () => _query = (
                  status: _query.status,
                  groupId: id,
                  equipmentId: null,
                  page: 1,
                ),
              ),
            ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilterDropdown<String>(
              label: 'Equipment',
              allLabel: 'All equipment',
              value: _query.equipmentId,
              options: equipment,
              onChanged: (id) => setState(
                () => _query = (
                  status: _query.status,
                  groupId: _query.groupId,
                  equipmentId: id,
                  page: 1,
                ),
              ),
            ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (result.hasError)
          MessageView.error(
            message: '${result.error}',
            onRetry: () => ref.invalidate(_faultsProvider(_query)),
          )
        else if (data == null)
          const LoadingView(label: 'Loading faults')
        else if (data.page.items.isEmpty)
          MessageView(
            icon: Icons.check_circle_outline,
            title: _query.status == FaultStatus.active
                ? 'No active faults reported'
                : 'No cleared faults recorded',
            detail: _query.status == FaultStatus.active
                ? 'This reflects what controllers have reported. Check the dashboard to see '
                      'whether they are online.'
                : null,
          )
        else ...[
          for (final fault in data.page.items) ...[
            _FaultCard(fault: fault, clock: clock),
            const SizedBox(height: 10),
          ],
          Pager(
            page: data.page.page,
            pageSize: data.page.pageSize,
            total: data.page.total,
            onPage: (page) => setState(
              () => _query = (
                status: _query.status,
                groupId: _query.groupId,
                equipmentId: _query.equipmentId,
                page: page,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ActiveSummary extends StatelessWidget {
  const _ActiveSummary({required this.result});

  final _FaultsResult result;

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          switch (result.total) {
            0 => 'No active faults',
            1 => '1 active fault',
            final count => '$count active faults',
          },
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: result.total > 0 ? Tokens.fault : Tokens.text,
          ),
        ),
        // Only systems with a fault are worth a line.
        for (final entry in result.counts)
          if (entry.active > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Icon(entry.icon, size: 20, color: entry.color),
                  const SizedBox(width: 10),
                  Expanded(child: Text(entry.name)),
                  Text('${entry.active}', style: const TextStyle(fontWeight: FontWeight.w700)),
                ],
              ),
            ),
      ],
    ),
  );
}

class _FaultCard extends StatelessWidget {
  const _FaultCard({required this.fault, required this.clock});

  final FaultRecord fault;
  final SiteClock clock;

  @override
  Widget build(BuildContext context) {
    final active = fault.status == FaultStatus.active;
    final color = !active
        ? Tokens.stopped
        : fault.critical
        ? Tokens.fault
        : Tokens.warning;
    final started = fault.occurredAt;
    final length = started == null
        ? null
        : formatDuration((fault.clearedAt ?? DateTime.now()).difference(started));
    final equipmentId = fault.equipmentId;
    return Panel(
      borderColor: active ? color : Tokens.border,
      onTap: equipmentId == null ? null : () => showEquipmentSheet(context, equipmentId),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                active ? Icons.warning_amber_rounded : Icons.check_circle_outline,
                color: color,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      faultLabel(fault.type),
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [fault.affected, if (fault.groupName != null) fault.groupName!].join(', '),
                      style: const TextStyle(color: Tokens.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusChip(label: active ? 'Active' : 'Cleared', color: color, strong: active),
              if (equipmentId != null)
                const Padding(
                  padding: EdgeInsets.only(left: 6, top: 2),
                  child: Icon(Icons.chevron_right, size: 20, color: Tokens.textSecondary),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 28,
            runSpacing: 10,
            children: [
              _Fact('Occurred', clock.format(fault.occurredAt)),
              if (length != null) _Fact(active ? 'Active for' : 'Lasted', length),
              if (active)
                _Fact('Last reported', clock.format(fault.lastReportedAt))
              else
                _Fact('Cleared', clock.format(fault.clearedAt)),
              if (active)
                _Fact(
                  'Data',
                  fault.quality == DataQuality.valid
                      ? 'Current'
                      : 'Stale: controller not reporting, fault not confirmed clear',
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(color: Tokens.textSecondary, fontSize: 13)),
      Text(value, style: const TextStyle(fontSize: 14.5)),
    ],
  );
}
