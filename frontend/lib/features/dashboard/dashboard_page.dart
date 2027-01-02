import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/layout.dart';
import '../../shared/widgets/page_body.dart';
import '../../shared/widgets/skeleton.dart';
import '../../shared/widgets/state_views.dart';
import 'activity_panel.dart';
import 'live_dashboard.dart';
import 'pressure_panel.dart';
import 'system_overview.dart';
import 'system_panel.dart';

/// From the most urgent to the least: is anything wrong, what is each system
/// doing now, and what happened before.
class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(liveDashboardProvider);
    final view = live.view;
    if (view == null) {
      return live.error == null
          ? const DashboardSkeleton()
          : MessageView.error(
            message: live.error!,
            onRetry: ref.read(liveDashboardProvider.notifier).retryNow,
          );
    }
    final layout = AppLayout.of(context);
    final clock = ref.watch(siteClockProvider);
    const gap = SizedBox(height: 16);
    final sensors = PressurePanel.sensorsOf(view);
    return PageBody(
      children: [
        SystemOverview(dashboard: view, clock: clock),
        gap,
        if (view.groups.isEmpty)
          const MessageView(
            icon: Icons.inventory_2_outlined,
            title: 'No equipment is configured for this site yet',
          )
        else
          SplitRow(
            columns: layout.isWide ? 2 : 1,
            gap: 16,
            children: [
              for (final group in view.groups)
                SystemPanel(group: group, clock: clock, fill: layout.isWide),
            ],
          ),
        gap,
        if (layout.isWide && sensors.isNotEmpty)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 8, child: PressurePanel(sensors: sensors)),
              const SizedBox(width: 16),
              const Expanded(flex: 5, child: ActivityPanel()),
            ],
          )
        else ...[
          if (sensors.isNotEmpty) ...[PressurePanel(sensors: sensors), gap],
          const ActivityPanel(),
        ],
      ],
    );
  }
}
