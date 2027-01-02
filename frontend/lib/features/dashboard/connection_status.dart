import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/motion.dart';
import '../../core/theme/palette.dart';
import 'live_dashboard.dart';

(String, Color) _describe(LinkStatus link, Palette p) => switch (link) {
  LinkStatus.live => ('Live data', p.running),
  LinkStatus.connecting => ('Connecting', p.textSecondary),
  LinkStatus.reconnecting => ('Reconnecting', p.warning),
};

/// Whether this browser is receiving updates. It says nothing about the
/// controllers, which the dashboard reports separately.
class ConnectionStatus extends ConsumerWidget {
  const ConnectionStatus({super.key, this.dot = true});

  final bool dot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final link = ref.watch(liveDashboardProvider.select((live) => live.link));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dot) ...[const ConnectionDot(), const SizedBox(width: 8)],
        Flexible(
          child: Text(
            _describe(link, context.palette).$1,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.fade,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }
}

class ConnectionDot extends ConsumerWidget {
  const ConnectionDot({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final link = ref.watch(liveDashboardProvider.select((live) => live.link));
    final color = _describe(link, context.palette).$2;
    return AnimatedContainer(
      duration: Motion.of(context, Motion.quick),
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.25), spreadRadius: 3)],
      ),
    );
  }
}
