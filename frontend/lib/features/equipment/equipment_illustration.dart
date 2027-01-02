import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/constants/labels.dart';
import '../../core/theme/motion.dart';
import '../../core/theme/palette.dart';
import '../../shared/models/dashboard.dart';
import '../../shared/models/enums.dart';
import 'illustrations/blueprint.dart';
import 'illustrations/machines.dart';

/// The one word, color and icon for what a piece of equipment is doing.
({String label, Color color, IconData icon}) equipmentState(
  Equipment item,
  Palette p,
) => switch (item.current.running) {
  RunningFeedback.running => (label: 'Running', color: p.running, icon: Icons.play_arrow_rounded),
  RunningFeedback.stopped => (label: 'Stopped', color: p.stopped, icon: Icons.stop_rounded),
  RunningFeedback.unknown when item.connectivity == Connectivity.offline => (
    label: 'Offline',
    color: p.textSecondary,
    icon: Icons.sensors_off_rounded,
  ),
  RunningFeedback.unknown => (
    label: 'Unknown',
    color: p.warning,
    icon: Icons.question_mark_rounded,
  ),
};

MachineDrawing _drawingFor(Equipment item) {
  final type = item.type.toUpperCase();
  if (item.isDiesel) return drawDieselEngine;
  if (type.contains('JOCKEY')) return drawJockeyPump;
  if (type.contains('BOOSTER')) return drawBoosterPump;
  return drawCentrifugalPump;
}

/// An engineering drawing of the equipment on a tinted tile. The impeller
/// turns only while valid running feedback is arriving, and the drawing fades
/// while the state is unknown.
class EquipmentIllustration extends StatefulWidget {
  const EquipmentIllustration({
    super.key,
    required this.equipment,
    required this.color,
    required this.width,
    required this.height,
  });

  final Equipment equipment;

  /// Color of the system the equipment belongs to.
  final Color color;
  final double width;
  final double height;

  @override
  State<EquipmentIllustration> createState() => _EquipmentIllustrationState();
}

class _EquipmentIllustrationState extends State<EquipmentIllustration>
    with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(vsync: this, duration: Motion.turn);

  bool get _running => widget.equipment.current.running == RunningFeedback.running;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(EquipmentIllustration old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (_running && !Motion.reduced(context)) {
      if (!_turn.isAnimating) _turn.repeat();
    } else {
      _turn.stop();
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final item = widget.equipment;
    final state = equipmentState(item, p);
    final alarm = item.hasOpenTrip || item.activeFaults.isNotEmpty;
    final lamp = alarm ? p.critical : state.color;
    final tint = alarm ? p.critical : widget.color;
    return Semantics(
      image: true,
      label: '${item.name}: ${state.label}',
      child: AnimatedContainer(
        duration: Motion.of(context, Motion.settle),
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: Color.alphaBlend(tint.withValues(alpha: 0.08), p.surfaceSecondary),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: alarm ? p.critical.withValues(alpha: 0.7) : p.border),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 7, 8, 5),
                child: AnimatedOpacity(
                  duration: Motion.of(context, Motion.settle),
                  opacity: item.current.running == RunningFeedback.unknown ? 0.4 : 1,
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _MachinePainter(
                        draw: _drawingFor(item),
                        palette: p,
                        accent: widget.color,
                        lit: _running,
                        turn: _turn,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 7,
              top: 7,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: lamp,
                  shape: BoxShape.circle,
                  boxShadow: [
                    if (alarm || _running)
                      BoxShadow(color: lamp.withValues(alpha: 0.55), blurRadius: 6),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MachinePainter extends CustomPainter {
  _MachinePainter({
    required this.draw,
    required this.palette,
    required this.accent,
    required this.lit,
    required this.turn,
  }) : super(repaint: turn);

  final MachineDrawing draw;
  final Palette palette;
  final Color accent;
  final bool lit;
  final Animation<double> turn;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / machineSize.width, size.height / machineSize.height);
    canvas
      ..translate(
        (size.width - machineSize.width * scale) / 2,
        (size.height - machineSize.height * scale) / 2,
      )
      ..scale(scale);
    draw(Blueprint(canvas, palette, accent), turn.value, lit);
  }

  @override
  bool shouldRepaint(_MachinePainter old) =>
      old.draw != draw || old.palette != palette || old.accent != accent || old.lit != lit;
}

/// Faults of one item in words, without saying "tripped" twice.
List<String> equipmentFaults(Equipment item) =>
    {
      if (item.hasOpenTrip)
        item.current.trip == SignalState.active ? 'Tripped' : 'Trip reported, not confirmed',
      for (final fault in item.activeFaults)
        if (fault.type != FaultType.pumpTrip) faultLabel(fault.type),
    }.toList();
