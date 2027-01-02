import 'package:flutter/material.dart';

import '../../core/theme/layout.dart';
import '../../core/theme/palette.dart';

/// Scrolling page content, kept to a readable width on very wide screens.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children, this.maxWidth = 2200});

  final List<Widget> children;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final gutter = AppLayout.of(context).gutter;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(gutter, 16, gutter, 24),
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
      ),
    );
  }
}

class PageHeading extends StatelessWidget {
  const PageHeading(this.title, {super.key, required this.detail});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(
        header: true,
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 24,
            height: 1.25,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.3,
          ),
        ),
      ),
      const SizedBox(height: 2),
      Text(detail, style: TextStyle(color: context.palette.textSecondary)),
    ],
  );
}
