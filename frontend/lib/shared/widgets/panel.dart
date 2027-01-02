import 'package:flutter/material.dart';

import '../../core/theme/motion.dart';
import '../../core/theme/palette.dart';

/// The bordered surface every card is built on. A faint light along its upper
/// edge and a soft shadow lift it off the page.
class Panel extends StatefulWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderColor,
    this.onTap,
    this.hoverable = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;
  final VoidCallback? onTap;

  /// Answers the pointer, for panels with something to open inside.
  final bool hoverable;

  @override
  State<Panel> createState() => _PanelState();
}

class _PanelState extends State<Panel> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final content = Padding(padding: widget.padding, child: widget.child);
    final border =
        widget.borderColor ??
        (_hovered && widget.hoverable ? Color.lerp(p.border, p.textSecondary, 0.45)! : p.border);
    final top = p.isDark ? Color.lerp(p.surface, p.surfaceRaised, 0.35)! : p.surface;
    return MouseRegion(
      onEnter: widget.hoverable ? (_) => setState(() => _hovered = true) : null,
      onExit: widget.hoverable ? (_) => setState(() => _hovered = false) : null,
      child: AnimatedContainer(
        duration: Motion.of(context, Motion.quick),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [top, p.surface],
            stops: const [0, 0.3],
          ),
          borderRadius: BorderRadius.circular(Palette.radius),
          boxShadow: [BoxShadow(color: p.shadow, blurRadius: 12, offset: const Offset(0, 4))],
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Palette.radius),
          border: Border.all(color: border),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: widget.onTap == null ? content : InkWell(onTap: widget.onTap, child: content),
        ),
      ),
    );
  }
}

/// The heading of a card, with an optional action or count at the end.
class PanelTitle extends StatelessWidget {
  const PanelTitle(this.text, {super.key, this.subtitle, this.leading, this.trailing});

  final String text;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (leading != null) ...[leading!, const SizedBox(width: 12)],
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              header: true,
              child: Text(
                text,
                style: const TextStyle(fontSize: 17, height: 1.25, fontWeight: FontWeight.w600),
              ),
            ),
            if (subtitle != null)
              Text(
                subtitle!,
                style: TextStyle(color: context.palette.textSecondary, fontSize: 13, height: 1.35),
              ),
          ],
        ),
      ),
      if (trailing != null) ...[const SizedBox(width: 12), trailing!],
    ],
  );
}
