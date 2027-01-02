import 'package:flutter/widgets.dart';

/// Three layouts for one app. Widgets ask for the layout, not for pixels.
enum AppLayout {
  /// Phones: one column, navigation at the bottom.
  compact,

  /// Tablets and small windows: icon rail, one or two columns.
  medium,

  /// Desktops and wall screens: full sidebar, two or three columns.
  wide;

  static AppLayout of(BuildContext context) => switch (MediaQuery.sizeOf(context).width) {
    < 700 => compact,
    < 1100 => medium,
    _ => wide,
  };

  /// Whether the full sidebar fits beside two columns of systems. Below this
  /// it would squeeze equipment names and states, so the icon rail stays.
  static bool fitsSidebar(BuildContext context) => MediaQuery.sizeOf(context).width >= 1260;

  bool get isCompact => this == compact;
  bool get isWide => this == wide;

  /// Space around the page and between its cards.
  double get gutter => isCompact ? 16 : 20;
}

/// Places widgets side by side at equal width, or stacks them.
///
/// Children must not contain a LayoutBuilder, because cards in the same row
/// are made equally tall.
class SplitRow extends StatelessWidget {
  const SplitRow({
    super.key,
    required this.children,
    required this.columns,
    this.gap = 20,
    this.equalHeight = true,
  });

  final List<Widget> children;
  final int columns;
  final double gap;
  final bool equalHeight;

  @override
  Widget build(BuildContext context) {
    Widget row(int start) {
      final content = Row(
        crossAxisAlignment: equalHeight ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
        children: [
          for (var i = start; i < start + columns; i += 1) ...[
            if (i > start) SizedBox(width: gap),
            Expanded(child: i < children.length ? children[i] : const SizedBox.shrink()),
          ],
        ],
      );
      return equalHeight ? IntrinsicHeight(child: content) : content;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var start = 0; start < children.length; start += columns) ...[
          if (start > 0) SizedBox(height: gap),
          if (columns == 1) children[start] else row(start),
        ],
      ],
    );
  }
}
