import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/labels.dart';
import '../../core/network/providers.dart';
import '../../core/theme/layout.dart';
import '../../core/theme/palette.dart';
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
import '../equipment/illustrations/system_emblem.dart';

typedef _Query = ({FaultStatus status, String? groupId, String? equipmentId, int page});

class _FaultsResult {
  const _FaultsResult({required this.page, required this.total, required this.counts});

  final PageOf<FaultRecord> page;
  final int total;

  /// Active faults by scope, adding up to [total].
  final List<({String name, GroupType? type, int active})> counts;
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
  final json = await ref
      .watch(apiClientProvider)
      .get(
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
      ...readList(
        summary['groups'],
        (group) => (
          name: group['name'] as String? ?? '',
          type: readEnum(GroupType.values, group['type'], GroupType.other),
          active: readInt(group['active']),
        ),
      ),
      (name: 'Site and controllers', type: null, active: readInt(summary['site'])),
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
        const PageHeading('Faults', detail: 'Shown as the controllers report them'),
        const SizedBox(height: 16),
        if (data != null && data.total > 0) ...[
          _ActiveSummary(result: data),
          const SizedBox(height: 16),
        ],
        FilterBar(
          leading: SegmentedButton<FaultStatus>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: FaultStatus.active, label: Text('Active')),
              ButtonSegment(value: FaultStatus.cleared, label: Text('Cleared')),
            ],
            selected: {_query.status},
            onSelectionChanged:
                (selection) => setState(
                  () =>
                      _query = (
                        status: selection.first,
                        groupId: _query.groupId,
                        equipmentId: _query.equipmentId,
                        page: 1,
                      ),
                ),
          ),
          filters: [
            FilterDropdown<String>(
              label: 'System',
              allLabel: 'All systems',
              value: _query.groupId,
              options: {for (final group in groups) group.id: group.name},
              onChanged:
                  (id) => setState(
                    () => _query = (status: _query.status, groupId: id, equipmentId: null, page: 1),
                  ),
            ),
            FilterDropdown<String>(
              label: 'Equipment',
              allLabel: 'All equipment',
              value: _query.equipmentId,
              options: equipment,
              onChanged:
                  (id) => setState(
                    () =>
                        _query = (
                          status: _query.status,
                          groupId: _query.groupId,
                          equipmentId: id,
                          page: 1,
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
            title:
                _query.status == FaultStatus.active
                    ? 'No active faults reported'
                    : 'No cleared faults recorded',
            detail:
                _query.status == FaultStatus.active
                    ? 'This reflects what controllers have reported. Check the dashboard to see '
                        'whether they are online.'
                    : null,
          )
        else ...[
          if (AppLayout.of(context).isWide)
            _FaultTable(faults: data.page.items, clock: clock)
          else
            for (final (index, fault) in data.page.items.indexed) ...[
              if (index > 0) const SizedBox(height: 12),
              _FaultCard(fault: fault, clock: clock),
            ],
          const SizedBox(height: 8),
          Pager(
            page: data.page.page,
            pageSize: data.page.pageSize,
            total: data.page.total,
            onPage:
                (page) => setState(
                  () =>
                      _query = (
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
    child: Wrap(
      spacing: 32,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          switch (result.total) {
            1 => '1 active fault',
            final count => '$count active faults',
          },
          style: TextStyle(
            fontSize: 24,
            height: 1.2,
            fontWeight: FontWeight.w600,
            color: result.total > 0 ? context.palette.criticalText : context.palette.text,
          ),
        ),
        // Only systems with a fault are worth a mention.
        for (final entry in result.counts)
          if (entry.active > 0)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (entry.type case final type?)
                  SystemEmblem(type: type, size: 22, framed: false)
                else
                  Icon(Icons.router_outlined, size: 20, color: context.palette.accent),
                const SizedBox(width: 8),
                Flexible(child: Text(entry.name)),
                const SizedBox(width: 8),
                Text('${entry.active}', style: const TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
      ],
    ),
  );
}

Color _faultColor(FaultRecord fault, Palette p) =>
    fault.status != FaultStatus.active
        ? p.textSecondary
        : fault.critical
        ? p.criticalText
        : p.warning;

String _faultLength(FaultRecord fault) {
  final started = fault.occurredAt;
  return started == null
      ? emDash
      : formatDuration((fault.clearedAt ?? DateTime.now()).difference(started));
}

const _unconfirmed = 'Stale: controller not reporting, fault not confirmed clear';

/// One line per fault, for screens wide enough to compare them.
class _FaultTable extends StatelessWidget {
  const _FaultTable({required this.faults, required this.clock});

  final List<FaultRecord> faults;
  final SiteClock clock;

  static const _flex = [5, 5, 4, 3, 4, 2];

  Widget _line(List<Widget> cells) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
    child: Row(
      children: [
        for (final (index, cell) in cells.indexed) ...[
          if (index > 0) const SizedBox(width: 16),
          Expanded(flex: _flex[index], child: Align(alignment: Alignment.centerLeft, child: cell)),
        ],
        const SizedBox(width: 24),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final active = faults.first.status == FaultStatus.active;
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: context.palette.surfaceSecondary,
            child: _line([
              for (final heading in [
                'Fault',
                'Equipment',
                'Occurred',
                active ? 'Active for' : 'Lasted',
                active ? 'Last reported' : 'Cleared',
                'Status',
              ])
                Text(
                  heading,
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ]),
          ),
          for (final (index, fault) in faults.indexed) ...[
            if (index > 0) const Divider(),
            _row(context, fault),
          ],
        ],
      ),
    );
  }

  Widget _row(BuildContext context, FaultRecord fault) {
    final active = fault.status == FaultStatus.active;
    final color = _faultColor(fault, context.palette);
    final equipmentId = fault.equipmentId;
    Widget two(String first, String? second, {Color? secondColor}) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(first, style: const TextStyle(fontWeight: FontWeight.w600)),
        if (second != null)
          Text(
            second,
            style: TextStyle(color: secondColor ?? context.palette.textSecondary, fontSize: 13),
          ),
      ],
    );
    return InkWell(
      onTap: equipmentId == null ? null : () => showEquipmentSheet(context, equipmentId),
      child: _line([
        Row(
          children: [
            Icon(active ? Icons.warning_amber_rounded : Icons.check_circle_outline, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: two(
                faultLabel(fault.type),
                active && fault.quality != DataQuality.valid ? _unconfirmed : null,
                secondColor: context.palette.warning,
              ),
            ),
          ],
        ),
        two(fault.affected, fault.groupName),
        Text(clock.format(fault.occurredAt)),
        Text(_faultLength(fault)),
        Text(clock.format(active ? fault.lastReportedAt : fault.clearedAt)),
        StatusChip(
          label: active ? 'Active' : 'Cleared',
          color: color,
          alarm: active && fault.critical,
        ),
      ]),
    );
  }
}

class _FaultCard extends StatelessWidget {
  const _FaultCard({required this.fault, required this.clock});

  final FaultRecord fault;
  final SiteClock clock;

  @override
  Widget build(BuildContext context) {
    final active = fault.status == FaultStatus.active;
    final color = _faultColor(fault, context.palette);
    final equipmentId = fault.equipmentId;
    return Panel(
      borderColor: active ? color : context.palette.border,
      onTap: equipmentId == null ? null : () => showEquipmentSheet(context, equipmentId),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(active ? Icons.warning_amber_rounded : Icons.check_circle_outline, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      faultLabel(fault.type),
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16.5),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [fault.affected, if (fault.groupName != null) fault.groupName!].join(', '),
                      style: TextStyle(color: context.palette.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusChip(
                label: active ? 'Active' : 'Cleared',
                color: color,
                alarm: active && fault.critical,
              ),
              if (equipmentId != null)
                Padding(
                  padding: const EdgeInsets.only(left: 6, top: 2),
                  child: Icon(Icons.chevron_right, size: 20, color: context.palette.textSecondary),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 28,
            runSpacing: 10,
            children: [
              _Fact('Occurred', clock.format(fault.occurredAt)),
              _Fact(active ? 'Active for' : 'Lasted', _faultLength(fault)),
              if (active)
                _Fact('Last reported', clock.format(fault.lastReportedAt))
              else
                _Fact('Cleared', clock.format(fault.clearedAt)),
              if (active)
                _Fact('Data', fault.quality == DataQuality.valid ? 'Current' : _unconfirmed),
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
      Text(label, style: TextStyle(color: context.palette.textSecondary, fontSize: 14)),
      Text(value, style: const TextStyle(fontSize: 15)),
    ],
  );
}
