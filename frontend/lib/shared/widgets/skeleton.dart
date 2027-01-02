import 'package:flutter/material.dart';

import '../../core/theme/layout.dart';
import '../../core/theme/motion.dart';
import '../../core/theme/palette.dart';
import 'panel.dart';

/// Breathes while content is loading. Holds still if less motion is wanted.
class SkeletonPulse extends StatefulWidget {
  const SkeletonPulse({super.key, required this.label, required this.child});

  /// What is loading, for screen readers.
  final String label;
  final Widget child;

  @override
  State<SkeletonPulse> createState() => _SkeletonPulseState();
}

class _SkeletonPulseState extends State<SkeletonPulse> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    Motion.reduced(context) ? _pulse.stop() : _pulse.repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.label,
    child: ExcludeSemantics(
      child: FadeTransition(
        opacity: Tween<double>(begin: 0.45, end: 1).animate(_pulse),
        child: widget.child,
      ),
    ),
  );
}

class Bone extends StatelessWidget {
  const Bone({super.key, this.width, required this.height, this.radius = 6});

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: context.palette.surfaceRaised,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

/// The outline of the dashboard, shown until the first snapshot arrives.
class DashboardSkeleton extends StatelessWidget {
  const DashboardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final layout = AppLayout.of(context);
    const panel = Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Bone(width: 40, height: 40, radius: 10),
              SizedBox(width: 12),
              Bone(width: 130, height: 16),
            ],
          ),
          SizedBox(height: 20),
          Bone(height: 64, radius: 10),
          SizedBox(height: 12),
          Bone(height: 64, radius: 10),
        ],
      ),
    );
    return SkeletonPulse(
      label: 'Loading the dashboard',
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(layout.gutter, 16, layout.gutter, 0),
        child: Column(
          children: [
            const Panel(
              child: Row(
                children: [
                  Bone(width: 40, height: 40, radius: 20),
                  SizedBox(width: 16),
                  Bone(width: 180, height: 22),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SplitRow(
              columns: layout.isWide ? 2 : 1,
              gap: 16,
              children: const [panel, panel, panel, panel],
            ),
          ],
        ),
      ),
    );
  }
}
