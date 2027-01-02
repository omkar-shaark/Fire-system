import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/models.dart';
import '../shared/brand_mark.dart';
import '../shared/pump_tile.dart';
import '../shared/status.dart';
import '../shared/theme.dart';
import 'dial_gauge.dart';

/// The panel on a computer: the overall state in a column that stays in view,
/// and every system beside it, filling the window without scrolling.
class DesktopPanel extends StatelessWidget {
  const DesktopPanel({
    super.key,
    required this.panel,
    required this.status,
    required this.onSignOut,
    required this.onToggleTheme,
  });

  final Panel? panel;
  final PanelStatus status;
  final VoidCallback onSignOut;
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 312,
          child: _StatusColumn(
            site: panel?.siteName,
            status: status,
            onSignOut: onSignOut,
            onToggleTheme: onToggleTheme,
          ),
        ),
        Expanded(child: panel == null ? const SizedBox() : _grid(panel!)),
      ],
    ),
  );

  Widget _grid(Panel panel) => LayoutBuilder(
    builder: (context, constraints) {
      const gap = 16.0;
      const edge = 20.0;
      final systems = panel.systems;
      final rows = (systems.length / 2).ceil();
      final smallest = MediaQuery.textScalerOf(context).scale(344);
      final share = (constraints.maxHeight - 2 * edge - gap * (rows - 1)) / math.max(rows, 1);
      Widget cell(int index) => index < systems.length
          ? _SystemPanel(
              systems[index],
              key: ValueKey(systems[index].name),
              faults: status.inContact ? panel.faultsIn(systems[index]) : null,
            )
          : const SizedBox();
      return SingleChildScrollView(
        padding: const EdgeInsets.all(edge),
        child: Column(
          children: [
            for (var row = 0; row < rows; row++)
              Padding(
                padding: EdgeInsets.only(top: row == 0 ? 0 : gap),
                child: SizedBox(
                  height: share.clamp(smallest, smallest * 1.5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: cell(row * 2)),
                      const SizedBox(width: gap),
                      Expanded(child: cell(row * 2 + 1)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _StatusColumn extends StatelessWidget {
  const _StatusColumn({
    required this.site,
    required this.status,
    required this.onSignOut,
    required this.onToggleTheme,
  });

  final String? site;
  final PanelStatus status;
  final VoidCallback onSignOut;
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final button = TextButton.styleFrom(
      foregroundColor: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      textStyle: const TextStyle(fontFamily: 'Barlow', fontSize: 17, fontWeight: FontWeight.w500),
    );
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      color: status.color,
      padding: const EdgeInsets.fromLTRB(28, 28, 24, 16),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white, fontSize: 18, height: 1.4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                BrandMark(size: 32),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'SAARK Fire',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 40),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (site != null) Text(site!),
                    const SizedBox(height: 6),
                    Semantics(
                      liveRegion: true,
                      header: true,
                      child: Text(
                        status.headline,
                        style: const TextStyle(
                          fontSize: 46,
                          height: 1.05,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (status.detail != null) ...[
                      const SizedBox(height: 16),
                      Text(status.detail!),
                    ],
                    if (status.faults.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      FaultList(status),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (status.updated != null)
              Text(status.updated!, style: const TextStyle(fontFeatures: tabularFigures)),
            const SizedBox(height: 4),
            Transform.translate(
              offset: const Offset(-12, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextButton.icon(
                    style: button,
                    onPressed: onToggleTheme,
                    icon: Icon(themeSwitchIcon(context), size: 20),
                    label: Text(themeSwitchLabel(context)),
                  ),
                  TextButton.icon(
                    style: button,
                    onPressed: onSignOut,
                    icon: const Icon(Icons.logout, size: 20),
                    label: const Text('Sign out'),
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

class _SystemPanel extends StatelessWidget {
  const _SystemPanel(this.system, {super.key, required this.faults});

  final PumpSystem system;
  final int? faults;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.tones.surface,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SystemTitle(system.name, faults: faults),
          const SizedBox(height: 12),
          Expanded(child: _body()),
        ],
      ),
    ),
  );

  Widget _body() {
    final readings = system.readings;
    final pumps = system.pumps;
    // A lone pump has room for a lamp that can be read from across the room.
    if (pumps.length == 1 && readings.length < 2) {
      final tile = PumpTile(
        pumps.single,
        wide: readings.isEmpty,
        lampSize: readings.isEmpty ? 112 : 48,
      );
      if (readings.isEmpty) return tile;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: DialGauge(readings.single)),
          const SizedBox(width: 16),
          Expanded(child: tile),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [for (final reading in readings) Expanded(child: DialGauge(reading))],
          ),
        ),
        const SizedBox(height: 16),
        PumpTiles(pumps),
      ],
    );
  }
}
