import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/tokens.dart';
import '../../shared/models/session.dart';
import '../../shared/widgets/brand.dart';
import '../../shared/widgets/notice_banner.dart';
import '../../shared/widgets/state_views.dart';
import '../auth/auth_controller.dart';
import 'live_dashboard.dart';

const _destinations = [
  (path: '/dashboard', label: 'Home', icon: Icons.home_outlined),
  (path: '/faults', label: 'Faults', icon: Icons.warning_amber_rounded),
  (path: '/history', label: 'History', icon: Icons.show_chart),
  (path: '/profile', label: 'Profile', icon: Icons.person_outline),
];

/// Site name on top, four buttons at the bottom, the page in between.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final site = ref.watch(currentSiteProvider);
    final live = ref.watch(liveDashboardProvider);
    final index = _destinations.indexWhere((d) => location.startsWith(d.path));
    final faults = live.snapshot?.activeFaultCount ?? 0;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Tokens.brand,
        foregroundColor: Tokens.onStrong,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        titleSpacing: 16,
        title: Row(
          children: [
            const BrandMark(),
            const SizedBox(width: 12),
            Expanded(child: _SiteName(site: site)),
          ],
        ),
      ),
      body: Column(
        children: [
          if (live.snapshot?.simulation ?? false)
            const NoticeBanner(
              icon: Icons.science_outlined,
              text: 'SIMULATION: test data, not real equipment',
              color: Tokens.diesel,
            ),
          if (live.link == LinkStatus.reconnecting)
            NoticeBanner(
              icon: Icons.cloud_off_outlined,
              text: 'No connection to the server. Reconnecting.',
              color: Tokens.warning,
              action: TextButton(
                onPressed: ref.read(liveDashboardProvider.notifier).retryNow,
                child: const Text('Retry'),
              ),
            )
          else if (live.snapshot?.brokerConnected == false)
            const NoticeBanner(
              icon: Icons.cloud_off_outlined,
              text: 'The server is not receiving controller data.',
              color: Tokens.warning,
            ),
          Expanded(
            child: site == null
                ? const MessageView(
                    icon: Icons.location_off_outlined,
                    title: 'No site is assigned to this account',
                    detail: 'Please contact your SAARK administrator.',
                  )
                : child,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index < 0 ? 0 : index,
        height: 68,
        backgroundColor: Tokens.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Tokens.accent.withValues(alpha: 0.15),
        onDestinationSelected: (i) => context.go(_destinations[i].path),
        destinations: [
          for (final d in _destinations)
            NavigationDestination(
              icon: Badge(
                isLabelVisible: d.path == '/faults' && faults > 0,
                label: Text('$faults'),
                backgroundColor: Tokens.fault,
                textColor: Tokens.onStrong,
                child: Icon(d.icon),
              ),
              label: d.label,
            ),
        ],
      ),
    );
  }
}

class _SiteName extends ConsumerWidget {
  const _SiteName({required this.site});

  final SiteInfo? site;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final sites = auth is SignedIn ? auth.profile.sites : const <SiteInfo>[];
    final label = Text(
      site?.name ?? 'SAARK Fire',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
    );
    if (sites.length < 2) return label;
    return Align(
      alignment: Alignment.centerLeft,
      child: PopupMenuButton<SiteInfo>(
        tooltip: 'Change site',
        color: Tokens.surface,
        onSelected: ref.read(currentSiteProvider.notifier).select,
        itemBuilder: (_) => [
          for (final option in sites) PopupMenuItem(value: option, child: Text(option.name)),
        ],
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [Flexible(child: label), const Icon(Icons.arrow_drop_down)],
        ),
      ),
    );
  }
}
