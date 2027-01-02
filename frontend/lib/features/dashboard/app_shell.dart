import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/layout.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/preferences.dart';
import '../../shared/widgets/notice_banner.dart';
import '../../shared/widgets/state_views.dart';
import '../auth/auth_controller.dart';
import 'live_dashboard.dart';
import 'side_nav.dart';
import 'top_bar.dart';

/// Navigation and header around the page: a sidebar on desktops, its icons on
/// tablets and a bar at the bottom on phones.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final layout = AppLayout.of(context);
    final site = ref.watch(currentSiteProvider);
    final live = ref.watch(liveDashboardProvider);
    final found = destinations.indexWhere((d) => location.startsWith(d.path));
    final index = found < 0 ? 0 : found;
    final faults = live.snapshot?.activeFaultCount ?? 0;
    final page = Column(
      children: [
        TopBar(site: site),
        if (live.link == LinkStatus.reconnecting)
          NoticeBanner(
            icon: Icons.cloud_off_outlined,
            text: 'No connection to the server. Reconnecting.',
            color: p.warning,
            action: TextButton(
              onPressed: ref.read(liveDashboardProvider.notifier).retryNow,
              child: const Text('Retry'),
            ),
          )
        else if (live.snapshot?.brokerConnected == false)
          NoticeBanner(
            icon: Icons.cloud_off_outlined,
            text: 'The server is not receiving controller data.',
            color: p.warning,
          ),
        Expanded(
          child:
              site == null
                  ? const MessageView(
                    icon: Icons.location_off_outlined,
                    title: 'No site is assigned to this account',
                    detail: 'Please contact your SAARK administrator.',
                  )
                  : child,
        ),
      ],
    );
    if (layout.isCompact) {
      return Scaffold(
        body: SafeArea(bottom: false, child: page),
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          height: 66,
          backgroundColor: p.sidebar,
          surfaceTintColor: Colors.transparent,
          indicatorColor: p.surfaceRaised,
          onDestinationSelected: (i) => context.go(destinations[i].path),
          destinations: [
            for (final d in destinations)
              NavigationDestination(
                key: ValueKey('nav-${d.label}'),
                icon: FaultBadge(count: d.path == '/faults' ? faults : 0, child: Icon(d.icon)),
                label: d.label,
              ),
          ],
        ),
      );
    }
    return Scaffold(
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SideNav(
            index: index,
            faults: faults,
            canExpand: AppLayout.fitsSidebar(context),
            collapsed:
                !AppLayout.fitsSidebar(context) || ref.watch(preferencesProvider).sidebarCollapsed,
            onSelect: context.go,
          ),
          Expanded(child: page),
        ],
      ),
    );
  }
}
