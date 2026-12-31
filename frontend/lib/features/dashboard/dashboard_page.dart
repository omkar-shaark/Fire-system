import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/widgets/page_body.dart';
import '../../shared/widgets/state_views.dart';
import 'group_card.dart';
import 'live_dashboard.dart';
import 'overall_status.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(liveDashboardProvider);
    final view = live.view;
    if (view == null) {
      return live.error == null
          ? const LoadingView(label: 'Loading')
          : MessageView.error(
              message: live.error!,
              onRetry: ref.read(liveDashboardProvider.notifier).retryNow,
            );
    }
    return PageBody(
      children: [
        OverallStatus(dashboard: view, clock: ref.watch(siteClockProvider)),
        for (final group in view.groups) ...[
          const SizedBox(height: 14),
          GroupCard(group: group),
        ],
        if (view.groups.isEmpty)
          const MessageView(
            icon: Icons.inventory_2_outlined,
            title: 'No equipment is configured for this site yet',
          ),
      ],
    );
  }
}
