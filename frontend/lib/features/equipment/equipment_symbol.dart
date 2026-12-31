import 'package:flutter/material.dart';

import '../../core/constants/labels.dart';
import '../../core/theme/motion.dart';
import '../../core/theme/tokens.dart';
import '../../shared/models/dashboard.dart';
import '../../shared/models/enums.dart';

/// Color of the running feedback, used by the symbol and the word beside it.
Color runningColor(RunningFeedback running) => switch (running) {
  RunningFeedback.running => Tokens.running,
  RunningFeedback.stopped => Tokens.stopped,
  RunningFeedback.unknown => Tokens.warning,
};

/// A round symbol for one piece of equipment. It turns only while valid
/// running feedback is arriving.
class EquipmentSymbol extends StatefulWidget {
  const EquipmentSymbol({super.key, required this.equipment, this.size = 48});

  final Equipment equipment;
  final double size;

  @override
  State<EquipmentSymbol> createState() => _EquipmentSymbolState();
}

class _EquipmentSymbolState extends State<EquipmentSymbol> with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(vsync: this, duration: Motion.turn);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(EquipmentSymbol old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final running = widget.equipment.current.running == RunningFeedback.running;
    if (running && !Motion.reduced(context)) {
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
    final equipment = widget.equipment;
    final running = equipment.current.running;
    final color = equipment.hasOpenTrip ? Tokens.fault : runningColor(running);
    return Semantics(
      image: true,
      label: '${equipment.name}: ${runningLabel(running)}',
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
        child: running == RunningFeedback.unknown
            ? Icon(Icons.question_mark, color: color, size: widget.size * 0.5)
            : RotationTransition(
                turns: _turn,
                child: Icon(
                  equipment.isDiesel ? Icons.settings : Icons.cyclone,
                  color: color,
                  size: widget.size * 0.6,
                ),
              ),
      ),
    );
  }
}
