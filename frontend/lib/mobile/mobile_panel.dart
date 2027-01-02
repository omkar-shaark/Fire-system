import 'package:flutter/material.dart';

import '../core/models.dart';
import '../shared/pump_tile.dart';
import '../shared/status.dart';
import '../shared/theme.dart';

/// The panel on a phone: the overall state on top, then the systems to scroll
/// through. A tablet gets two columns.
class MobilePanel extends StatelessWidget {
  const MobilePanel({
    super.key,
    required this.panel,
    required this.status,
    required this.onRefresh,
    required this.onSignOut,
    required this.onToggleTheme,
  });

  final Panel? panel;
  final PanelStatus status;
  final Future<void> Function() onRefresh;
  final VoidCallback onSignOut;
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final panel = this.panel;
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          padding: EdgeInsets.only(bottom: 16 + MediaQuery.paddingOf(context).bottom),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            _Band(
              site: panel?.siteName ?? 'SAARK Fire',
              status: status,
              onSignOut: onSignOut,
              onToggleTheme: onToggleTheme,
            ),
            if (panel != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: _cards(context, panel),
              ),
          ],
        ),
      ),
    );
  }

  Widget _cards(BuildContext context, Panel panel) {
    Widget column(Iterable<PumpSystem> systems) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final system in systems)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: _SystemCard(
              system,
              key: ValueKey(system.name),
              faults: status.inContact ? panel.faultsIn(system) : null,
            ),
          ),
      ],
    );
    final systems = panel.systems;
    if (MediaQuery.sizeOf(context).width < 700) return column(systems);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: column([for (var i = 0; i < systems.length; i += 2) systems[i]])),
        const SizedBox(width: 12),
        Expanded(child: column([for (var i = 1; i < systems.length; i += 2) systems[i]])),
      ],
    );
  }
}

class _Band extends StatelessWidget {
  const _Band({
    required this.site,
    required this.status,
    required this.onSignOut,
    required this.onToggleTheme,
  });

  final String site;
  final PanelStatus status;
  final VoidCallback onSignOut;
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 250),
    color: status.color,
    child: DefaultTextStyle.merge(
      style: const TextStyle(color: Colors.white, fontSize: 17, height: 1.35),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      site,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                  ),
                  Transform.translate(
                    offset: const Offset(12, 0),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: themeSwitchLabel(context),
                          onPressed: onToggleTheme,
                          color: Colors.white,
                          icon: Icon(themeSwitchIcon(context)),
                        ),
                        IconButton(
                          tooltip: 'Sign out',
                          onPressed: onSignOut,
                          color: Colors.white,
                          icon: const Icon(Icons.logout),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                header: true,
                child: Text(
                  status.headline,
                  style: const TextStyle(fontSize: 34, height: 1.1, fontWeight: FontWeight.w600),
                ),
              ),
              if (status.detail != null) ...[const SizedBox(height: 6), Text(status.detail!)],
              if (status.faults.isNotEmpty) ...[const SizedBox(height: 8), FaultList(status)],
              if (status.updated != null) ...[
                const SizedBox(height: 10),
                Text(
                  status.updated!,
                  style: const TextStyle(fontFeatures: tabularFigures, fontSize: 16),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

class _SystemCard extends StatelessWidget {
  const _SystemCard(this.system, {super.key, required this.faults});

  final PumpSystem system;
  final int? faults;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.tones.surface,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SystemTitle(system.name, faults: faults),
          const SizedBox(height: 12),
          if (system.readings.isNotEmpty) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (index, reading) in system.readings.indexed) ...[
                  if (index > 0) const SizedBox(width: 20),
                  Expanded(child: _ReadingBar(reading)),
                ],
              ],
            ),
            const SizedBox(height: 16),
          ],
          PumpTiles(system.pumps),
        ],
      ),
    ),
  );
}

/// The number, over a slim bar that shows where it lies on the gauge's scale.
class _ReadingBar extends StatelessWidget {
  const _ReadingBar(this.reading);

  final Reading reading;

  @override
  Widget build(BuildContext context) {
    final tones = context.tones;
    final value = reading.value;
    final max = reading.max;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(reading.name, style: TextStyle(color: tones.muted)),
          const SizedBox(height: 2),
          if (value == null)
            Text(
              'No reading',
              style: TextStyle(
                color: tones.caution,
                fontSize: 19,
                height: 30 / 19,
                fontWeight: FontWeight.w500,
              ),
            )
          else
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text.rich(
                TextSpan(
                  text: value.toStringAsFixed(1),
                  style: const TextStyle(
                    fontSize: 30,
                    height: 1,
                    fontWeight: FontWeight.w500,
                    fontFeatures: tabularFigures,
                  ),
                  children: [
                    TextSpan(
                      text: ' ${reading.unit}',
                      style: TextStyle(fontSize: 17, color: tones.muted),
                    ),
                  ],
                ),
              ),
            ),
          if (max != null) ...[
            const SizedBox(height: 8),
            ExcludeSemantics(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  value: value == null ? 0 : (value / max).clamp(0, 1).toDouble(),
                  minHeight: 4,
                  color: Theme.of(context).colorScheme.primary,
                  backgroundColor: tones.line,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
