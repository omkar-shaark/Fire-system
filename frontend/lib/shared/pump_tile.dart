import 'package:flutter/material.dart';

import '../core/models.dart';
import 'pump_lamp.dart';
import 'theme.dart';

/// One pump: its lamp, state, name and mode, tinted by state.
class PumpTile extends StatelessWidget {
  const PumpTile(this.pump, {super.key, this.wide = false, this.lampSize = 40});

  final Pump pump;

  /// Name beside the lamp instead of under it, for a tile with a row to itself.
  final bool wide;
  final double lampSize;

  @override
  Widget build(BuildContext context) {
    final tones = context.tones;
    final (label, color, well) = switch (pump.state) {
      PumpState.running => ('Running', tones.running, tones.runningWell),
      PumpState.stopped => ('Stopped', tones.ink, tones.well),
      PumpState.tripped => ('Tripped', tones.fault, tones.faultWell),
      PumpState.unknown => ('Unknown', tones.muted, tones.well),
    };
    final (mode, modeColor) = switch (pump.mode) {
      PumpMode.auto => ('Auto mode', tones.muted),
      PumpMode.manual => ('Manual mode', tones.caution),
      PumpMode.off => ('Switched off', tones.caution),
      PumpMode.unknown => ('Mode unknown', tones.muted),
    };
    final state = Text(
      label,
      style: TextStyle(fontSize: 17, height: 1.25, fontWeight: FontWeight.w600, color: color),
    );
    final name = Text(
      pump.name,
      style: const TextStyle(fontSize: 17, height: 1.25, fontWeight: FontWeight.w500),
    );
    final modeText = Text(mode, style: TextStyle(color: modeColor, height: 1.3));
    final lamp = PumpLamp(pump.state, size: lampSize);
    return MergeSemantics(
      child: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: well, borderRadius: BorderRadius.circular(10)),
        child: wide
            ? Row(
                children: [
                  lamp,
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [name, state, modeText],
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [lamp, const SizedBox(width: 10), Expanded(child: state)],
                  ),
                  const SizedBox(height: 10),
                  name,
                  modeText,
                ],
              ),
      ),
    );
  }
}

/// A system's pumps: side by side when they fit, otherwise one under the other.
class PumpTiles extends StatelessWidget {
  const PumpTiles(this.pumps, {super.key});

  final List<Pump> pumps;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final needed = MediaQuery.textScalerOf(context).scale(150) * pumps.length;
      if (pumps.length > 1 && constraints.maxWidth >= needed) {
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, pump) in pumps.indexed) ...[
                if (index > 0) const SizedBox(width: 8),
                Expanded(child: PumpTile(pump)),
              ],
            ],
          ),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, pump) in pumps.indexed) ...[
            if (index > 0) const SizedBox(height: 8),
            PumpTile(pump, wide: true),
          ],
        ],
      );
    },
  );
}
