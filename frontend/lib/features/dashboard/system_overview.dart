import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/labels.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/layout.dart';
import '../../core/theme/motion.dart';
import '../../core/theme/palette.dart';
import '../../shared/models/dashboard.dart';
import '../../shared/models/enums.dart';
import '../../shared/widgets/panel.dart';
import '../../shared/widgets/status_chip.dart';
import '../equipment/equipment_sheet.dart';

/// One answer to "is anything wrong?", then the site in five figures. Below
/// them, every open fault by name.
class SystemOverview extends StatelessWidget {
  const SystemOverview({super.key, required this.dashboard, required this.clock});

  final Dashboard dashboard;
  final SiteClock clock;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final layout = AppLayout.of(context);
    final running =
        dashboard.allEquipment
            .where((item) => item.current.running == RunningFeedback.running)
            .length;
    final stopped =
        dashboard.allEquipment
            .where((item) => item.current.running == RunningFeedback.stopped)
            .length;
    // Zero would be a claim. Without any feedback there is no number to give.
    final known = running + stopped > 0;
    final faults = dashboard.activeFaultCount;
    final seen = dashboard.controllers
        .map((c) => c.lastSeenAt)
        .nonNulls
        .fold<DateTime?>(
          null,
          (latest, time) => latest == null || time.isAfter(latest) ? time : latest,
        );
    final metrics = [
      _Metric(
        icon: Icons.precision_manufacturing_outlined,
        label: 'Total equipment',
        value: '${dashboard.equipmentCount}',
      ),
      _Metric(
        icon: Icons.play_circle_outline_rounded,
        label: 'Equipment running',
        value: known ? '$running' : emDash,
        color: running > 0 ? p.running : null,
      ),
      _Metric(
        icon: Icons.stop_circle_outlined,
        label: 'Equipment stopped',
        value: known ? '$stopped' : emDash,
      ),
      _Metric(
        icon: Icons.warning_amber_rounded,
        label: 'Active faults',
        value: '$faults',
        color: faults > 0 ? p.criticalText : null,
      ),
      _Metric(
        icon: Icons.schedule_rounded,
        label: 'Last report',
        value: clock.format(seen, 'HH:mm:ss'),
      ),
    ];
    final status = _FaultStatus(dashboard: dashboard, lastSeen: clock.format(seen, 'd MMM, HH:mm'));
    final Widget strip;
    if (layout.isWide) {
      strip = SizedBox(
        height: 84,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 9, child: status),
            for (final metric in metrics) ...[
              const VerticalDivider(width: 1, indent: 18, endIndent: 18),
              Expanded(flex: 4, child: metric),
            ],
          ],
        ),
      );
    } else {
      final columns = layout.isCompact ? 3 : 5;
      strip = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          status,
          const Divider(),
          for (var start = 0; start < metrics.length; start += columns)
            Padding(
              padding: EdgeInsets.fromLTRB(0, start == 0 ? 12 : 0, 0, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final metric in metrics.skip(start).take(columns))
                    // The time is wider than a count.
                    Expanded(child: metric),
                ],
              ),
            ),
        ],
      );
    }
    final alarms = <_Alarm>[
      for (final item in dashboard.allEquipment)
        for (final fault in item.activeFaults)
          _Alarm(fault: fault, source: item.name, equipmentId: item.id, clock: clock),
      for (final fault in dashboard.siteFaults)
        _Alarm(fault: fault, source: null, equipmentId: null, clock: clock),
    ];
    const shown = 3;
    return Panel(
      padding: EdgeInsets.zero,
      borderColor: faults > 0 ? p.critical : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          strip,
          for (final alarm in alarms.take(shown)) ...[
            Divider(color: p.critical.withValues(alpha: 0.35)),
            alarm,
          ],
          if (alarms.length > shown || faults > alarms.length) ...[
            Divider(color: p.critical.withValues(alpha: 0.35)),
            TextButton(
              onPressed: () => context.go('/faults'),
              child: Text('View all $faults active faults'),
            ),
          ],
        ],
      ),
    );
  }
}

/// The worst condition wins. Green appears only while the controller is
/// reporting, and it speaks of faults, not of readiness.
class _FaultStatus extends StatelessWidget {
  const _FaultStatus({required this.dashboard, required this.lastSeen});

  final Dashboard dashboard;
  final String lastSeen;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final faults = dashboard.activeFaultCount;
    final online = dashboard.connectivity == Connectivity.online;
    final (title, detail, icon, fill, ink) =
        !online
            ? (
              dashboard.connectivity == Connectivity.offline
                  ? 'Controller offline'
                  : 'Status unknown',
              'Equipment state not known since $lastSeen',
              Icons.sensors_off_rounded,
              Palette.caution,
              Palette.onCaution,
            )
            : faults > 0
            ? (
              faults == 1 ? '1 active fault' : '$faults active faults',
              'Check the local fire control panel',
              Icons.warning_amber_rounded,
              Palette.alarm,
              Palette.onAlarm,
            )
            : (
              'No faults reported',
              'Controller online and reporting',
              Icons.check_rounded,
              null,
              p.text,
            );
    return Semantics(
      liveRegion: true,
      container: true,
      child: AnimatedContainer(
        duration: Motion.of(context, Motion.settle),
        color: fill ?? Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: (fill == null ? p.running : ink).withValues(alpha: 0.14),
                border: Border.all(color: (fill == null ? p.running : ink).withValues(alpha: 0.5)),
              ),
              child: Icon(icon, size: 25, color: fill == null ? p.running : ink),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: ink,
                      fontSize: 21,
                      height: 1.25,
                      letterSpacing: -0.3,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    detail,
                    maxLines: AppLayout.of(context).isCompact ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fill == null ? p.textSecondary : ink,
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.label, required this.value, this.color});

  final IconData icon;
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LayoutBuilder(
              builder:
                  (context, box) => Row(
                    children: [
                      // The words matter more than the icon where space is short.
                      if (box.maxWidth >= 145 && !AppLayout.of(context).isCompact) ...[
                        Icon(icon, size: 15, color: color ?? p.textSecondary),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(
                          label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: p.textSecondary, fontSize: 12.5, height: 1.3),
                        ),
                      ),
                    ],
                  ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                maxLines: 1,
                style: TextStyle(
                  color: color ?? p.text,
                  fontSize: value.length > 5 ? 20 : 26,
                  height: value.length > 5 ? 1.5 : 1.15,
                  letterSpacing: -0.5,
                  fontWeight: FontWeight.w600,
                  fontFeatures: tabular,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One open fault: where, what, how severe and since when, as reported.
class _Alarm extends StatelessWidget {
  const _Alarm({
    required this.fault,
    required this.source,
    required this.equipmentId,
    required this.clock,
  });

  final ActiveFault fault;
  final String? source;
  final String? equipmentId;
  final SiteClock clock;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = fault.critical ? p.criticalText : p.warning;
    final started = fault.occurredAt;
    final title = Text(
      [if (source != null) source, faultLabel(fault.type)].join(': '),
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    );
    final since = Text(
      started == null
          ? 'Start time not reported'
          : 'Since ${clock.format(started, 'd MMM, HH:mm:ss')}',
      style: TextStyle(color: p.textSecondary, fontSize: 13, fontFeatures: tabular),
    );
    final compact = AppLayout.of(context).isCompact;
    return InkWell(
      onTap:
          () =>
              equipmentId == null
                  ? context.go('/faults')
                  : showEquipmentSheet(context, equipmentId!),
      child: Ink(
        color: p.critical.withValues(alpha: 0.07),
        padding: const EdgeInsets.fromLTRB(18, 10, 12, 10),
        child: Row(
          children: [
            StatusChip(
              label: fault.critical ? 'Critical' : 'Warning',
              color: color,
              icon: Icons.warning_amber_rounded,
              alarm: fault.critical,
            ),
            const SizedBox(width: 14),
            Expanded(
              child:
                  compact
                      ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [title, since],
                      )
                      : Row(
                        children: [
                          Flexible(child: title),
                          const SizedBox(width: 16),
                          Flexible(child: since),
                        ],
                      ),
            ),
            Icon(Icons.chevron_right_rounded, color: p.textSecondary, semanticLabel: 'View'),
          ],
        ),
      ),
    );
  }
}
