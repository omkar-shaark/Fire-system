import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';

/// A state shown as icon and text together, never by color alone.
class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.tooltip,
    this.strong = false,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final String? tooltip;

  /// Solid background, for states that need attention.
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final foreground = strong ? Tokens.onStrong : color;
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: strong ? color : color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: strong ? color : color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: foreground),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: foreground, fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
    return tooltip == null ? chip : Tooltip(message: tooltip, child: chip);
  }
}
