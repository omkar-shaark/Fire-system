import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/preferences.dart';
import '../../shared/widgets/brand.dart';
import '../auth/auth_controller.dart';
import 'connection_status.dart';

typedef Destination = ({String path, String label, IconData icon});

const destinations = <Destination>[
  (path: '/dashboard', label: 'Dashboard', icon: Icons.space_dashboard_outlined),
  (path: '/faults', label: 'Faults', icon: Icons.warning_amber_rounded),
  (path: '/history', label: 'History', icon: Icons.show_chart_rounded),
  (path: '/profile', label: 'Profile', icon: Icons.person_outline_rounded),
];

/// Navigation at the side: 232 wide with labels, or 72 wide with icons.
class SideNav extends ConsumerWidget {
  const SideNav({
    super.key,
    required this.index,
    required this.faults,
    required this.collapsed,
    required this.canExpand,
    required this.onSelect,
  });

  final int index;
  final int faults;
  final bool collapsed;
  final bool canExpand;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final auth = ref.watch(authProvider);
    final profile = auth is SignedIn ? auth.profile : null;
    final name =
        profile == null
            ? ''
            : profile.displayName.isEmpty
            ? profile.userId
            : profile.displayName;
    final role = ref.watch(currentSiteProvider)?.role;
    final roomy = MediaQuery.sizeOf(context).height >= 560;
    return AnimatedContainer(
      duration: Motion.of(context, Motion.settle),
      curve: Motion.curve,
      width: collapsed ? 72 : 232,
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        color: p.sidebar,
        border: Border(right: BorderSide(color: p.border)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 60,
              child: _Line(
                collapsed: collapsed,
                leading: const BrandMark(size: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _line('SAARK Fire', size: 16, weight: FontWeight.w700),
                    _line('Protection monitoring', size: 12, color: p.textSecondary),
                  ],
                ),
              ),
            ),
            Divider(color: p.border),
            const SizedBox(height: 12),
            for (final (i, d) in destinations.indexed)
              _Item(
                key: ValueKey('nav-${d.label}'),
                destination: d,
                count: d.path == '/faults' ? faults : 0,
                selected: i == index,
                collapsed: collapsed,
                onTap: () => onSelect(d.path),
              ),
            const Spacer(),
            if (roomy) ...[
              _Line(
                collapsed: collapsed,
                tooltip: 'View-only monitoring',
                leading: Icon(Icons.visibility_outlined, size: 20, color: p.textSecondary),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _line('View-only monitoring', size: 13, weight: FontWeight.w500),
                    _line(
                      'Equipment is operated at the local fire control panel.',
                      size: 12,
                      color: p.textSecondary,
                      lines: 3,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _Line(
                collapsed: collapsed,
                leading: const ConnectionDot(),
                child: const ConnectionStatus(dot: false),
              ),
              const SizedBox(height: 12),
              Divider(color: p.border),
              const SizedBox(height: 10),
              if (name.isNotEmpty)
                _Line(
                  collapsed: collapsed,
                  tooltip: name,
                  leading: Avatar(name: name),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _line(name, size: 13, weight: FontWeight.w600),
                      _line(
                        role == 'SAARK_ADMIN' ? 'SAARK administrator' : 'Client viewer',
                        size: 12,
                        color: p.textSecondary,
                      ),
                    ],
                  ),
                ),
            ],
            if (canExpand)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                child: Align(
                  alignment: collapsed ? Alignment.center : Alignment.centerRight,
                  child: IconButton(
                    tooltip: collapsed ? 'Expand sidebar' : 'Collapse sidebar',
                    onPressed: ref.read(preferencesProvider.notifier).toggleSidebar,
                    icon: Icon(
                      collapsed
                          ? Icons.keyboard_double_arrow_right_rounded
                          : Icons.keyboard_double_arrow_left_rounded,
                    ),
                  ),
                ),
              )
            else
              const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _line(
    String text, {
    required double size,
    FontWeight weight = FontWeight.w400,
    Color? color,
    int lines = 1,
  }) => Text(
    text,
    maxLines: lines,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(fontSize: size, height: 1.35, fontWeight: weight, color: color),
  );
}

/// An icon that keeps its place, and text that fades as the sidebar narrows.
class _Line extends StatelessWidget {
  const _Line({
    required this.collapsed,
    required this.leading,
    required this.child,
    this.tooltip = '',
  });

  final bool collapsed;
  final Widget leading;
  final Widget child;
  final String tooltip;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: collapsed ? tooltip : '',
    child: Padding(
      padding: const EdgeInsets.only(left: 12, right: 11),
      child: Row(
        children: [
          SizedBox(width: 48, child: Center(child: leading)),
          Expanded(
            child: AnimatedOpacity(
              duration: Motion.of(context, Motion.quick),
              opacity: collapsed ? 0 : 1,
              child: Padding(padding: const EdgeInsets.only(left: 4), child: child),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Item extends StatelessWidget {
  const _Item({
    super.key,
    required this.destination,
    required this.count,
    required this.selected,
    required this.collapsed,
    required this.onTap,
  });

  final Destination destination;
  final int count;
  final bool selected;
  final bool collapsed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      selected: selected,
      button: true,
      label: destination.label,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Tooltip(
          message: collapsed ? destination.label : '',
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Material(
                  color: selected ? p.surfaceRaised : Colors.transparent,
                  borderRadius: BorderRadius.circular(Palette.radiusSmall),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: onTap,
                    child: SizedBox(
                      height: 44,
                      child: Row(
                        children: [
                          SizedBox(
                            width: 47,
                            child: Center(
                              child: FaultBadge(
                                count: collapsed ? count : 0,
                                child: Icon(
                                  destination.icon,
                                  size: 21,
                                  color: selected ? p.accent : p.textSecondary,
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            // The badge lies over the label's space, so that it
                            // needs no room while the sidebar is still narrow.
                            child: Stack(
                              alignment: Alignment.centerLeft,
                              children: [
                                AnimatedOpacity(
                                  duration: Motion.of(context, Motion.quick),
                                  opacity: collapsed ? 0 : 1,
                                  child: Text(
                                    destination.label,
                                    maxLines: 1,
                                    softWrap: false,
                                    overflow: TextOverflow.clip,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                                      color: selected ? p.text : p.textSecondary,
                                    ),
                                  ),
                                ),
                                if (!collapsed && count > 0)
                                  Positioned(
                                    right: 10,
                                    child: Badge(
                                      label: Text('$count'),
                                      backgroundColor: Palette.alarm,
                                      textColor: Palette.onAlarm,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // The mark of the current page, on the edge of the sidebar.
              Positioned(
                left: 0,
                top: 10,
                bottom: 10,
                child: AnimatedContainer(
                  duration: Motion.of(context, Motion.quick),
                  width: selected ? 3 : 0,
                  decoration: BoxDecoration(
                    color: p.accent,
                    borderRadius: const BorderRadius.horizontal(right: Radius.circular(3)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FaultBadge extends StatelessWidget {
  const FaultBadge({super.key, required this.count, required this.child});

  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) => Badge(
    isLabelVisible: count > 0,
    label: Text('$count'),
    backgroundColor: Palette.alarm,
    textColor: Palette.onAlarm,
    child: child,
  );
}

class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: p.surfaceRaised,
        shape: BoxShape.circle,
        border: Border.all(color: p.border),
      ),
      child: Text(
        name.characters.first.toUpperCase(),
        style: const TextStyle(fontSize: 13, height: 1, fontWeight: FontWeight.w600),
      ),
    );
  }
}
