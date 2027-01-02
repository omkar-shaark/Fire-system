import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/platform/browser.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/layout.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/preferences.dart';
import '../../shared/models/session.dart';
import '../../shared/widgets/brand.dart';
import '../auth/auth_controller.dart';
import 'connection_status.dart';
import 'live_dashboard.dart';
import 'side_nav.dart';

/// The site on the left; simulation, connection and tools on the right.
class TopBar extends ConsumerWidget {
  const TopBar({super.key, required this.site});

  final SiteInfo? site;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final layout = AppLayout.of(context);
    final snapshot = ref.watch(liveDashboardProvider).snapshot;
    final faults = snapshot?.activeFaultCount ?? 0;
    final auth = ref.watch(authProvider);
    final profile = auth is SignedIn ? auth.profile : null;
    final simulation = snapshot?.simulation ?? false;
    final divider = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: SizedBox(height: 22, child: VerticalDivider(width: 1, color: p.border)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 60,
          padding: EdgeInsets.only(left: layout.gutter, right: layout.isCompact ? 16 : 12),
          decoration: BoxDecoration(
            color: p.sidebar,
            border: Border(bottom: BorderSide(color: p.border)),
          ),
          child: Row(
            children: [
              if (layout.isCompact) ...[const BrandMark(size: 30), const SizedBox(width: 12)],
              Expanded(child: _SiteName(site: site)),
              const SizedBox(width: 16),
              if (simulation && layout.isWide) ...[const SimulationBadge(), divider],
              const ConnectionStatus(),
              if (layout.isWide && snapshot?.serverTime != null) ...[
                divider,
                Text(
                  'Synced ${ref.watch(siteClockProvider).format(snapshot!.serverTime, 'HH:mm:ss')}',
                  style: TextStyle(color: p.textSecondary, fontSize: 13, fontFeatures: tabular),
                ),
              ],
              if (!layout.isCompact) ...[
                divider,
                IconButton(
                  tooltip: faults == 0 ? 'No active faults' : 'View active faults',
                  onPressed: () => context.go('/faults'),
                  icon: FaultBadge(
                    count: faults,
                    child: const Icon(Icons.notifications_none_rounded),
                  ),
                ),
                IconButton(
                  tooltip: p.isDark ? 'Use light theme' : 'Use dark theme',
                  onPressed: ref.read(preferencesProvider.notifier).toggleTheme,
                  icon: Icon(p.isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
                ),
                if (fullscreenSupported)
                  const IconButton(
                    tooltip: 'Fullscreen',
                    onPressed: toggleFullscreen,
                    icon: Icon(Icons.fullscreen_rounded, size: 23),
                  ),
                if (profile != null)
                  IconButton(
                    tooltip: 'Your profile',
                    onPressed: () => context.go('/profile'),
                    icon: Avatar(
                      name: profile.displayName.isEmpty ? profile.userId : profile.displayName,
                    ),
                  ),
              ],
            ],
          ),
        ),
        // No room beside the site name, but never left out.
        if (simulation && !layout.isWide) const SimulationBadge(strip: true),
      ],
    );
  }
}

/// Says that nothing on the screen is real. Stays for as long as that is so.
class SimulationBadge extends StatelessWidget {
  const SimulationBadge({super.key, this.strip = false});

  /// Across the full width, instead of a label in the header.
  final bool strip;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      container: true,
      child: Container(
        height: 30,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Color.alphaBlend(p.accent.withValues(alpha: 0.14), p.sidebar),
          borderRadius: strip ? null : BorderRadius.circular(6),
          border:
              strip
                  ? Border(bottom: BorderSide(color: p.accent.withValues(alpha: 0.5)))
                  : Border.all(color: p.accent.withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisSize: strip ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CustomPaint(size: const Size(18, 30), painter: _Hatch(p.accent)),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                'SIMULATION · TEST DATA ONLY',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: p.accent,
                  fontSize: 12,
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                ),
              ),
            ),
            const SizedBox(width: 10),
            if (strip) CustomPaint(size: const Size(18, 30), painter: _Hatch(p.accent)),
          ],
        ),
      ),
    );
  }
}

/// The diagonal stripes of a test area.
class _Hatch extends CustomPainter {
  const _Hatch(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = color.withValues(alpha: 0.75)
          ..strokeWidth = 3;
    canvas.clipRect(Offset.zero & size);
    for (var x = -size.height; x < size.width + size.height; x += 8) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), paint);
    }
  }

  @override
  bool shouldRepaint(_Hatch old) => old.color != color;
}

class _SiteName extends ConsumerWidget {
  const _SiteName({required this.site});

  final SiteInfo? site;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final auth = ref.watch(authProvider);
    final sites = auth is SignedIn ? auth.profile.sites : const <SiteInfo>[];
    final location = site?.location;
    final label = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          site?.name ?? 'SAARK Fire',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 16,
            height: 1.3,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
        ),
        if (location != null)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.location_on_outlined, size: 13, color: p.textSecondary),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  location,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.textSecondary, fontSize: 12.5, height: 1.35),
                ),
              ),
            ],
          ),
      ],
    );
    return Align(
      alignment: Alignment.centerLeft,
      child:
          sites.length < 2
              ? label
              : PopupMenuButton<SiteInfo>(
                tooltip: 'Change site',
                color: p.surfaceRaised,
                onSelected: ref.read(currentSiteProvider.notifier).select,
                itemBuilder:
                    (_) => [
                      for (final option in sites)
                        PopupMenuItem(value: option, child: Text(option.name)),
                    ],
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [Flexible(child: label), const Icon(Icons.arrow_drop_down)],
                ),
              ),
    );
  }
}
