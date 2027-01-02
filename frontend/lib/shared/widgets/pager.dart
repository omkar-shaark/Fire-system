import 'package:flutter/material.dart';

import '../../core/theme/palette.dart';

class Pager extends StatelessWidget {
  const Pager({
    super.key,
    required this.page,
    required this.pageSize,
    required this.total,
    required this.onPage,
  });

  final int page;
  final int pageSize;
  final int total;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    final first = (page - 1) * pageSize + 1;
    final last = page * pageSize < total ? page * pageSize : total;
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(
          total == 0 ? '0 records' : '$first–$last of $total',
          style: TextStyle(color: context.palette.textSecondary, fontSize: 14),
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: 'Previous page',
          onPressed: page > 1 ? () => onPage(page - 1) : null,
          icon: const Icon(Icons.chevron_left),
        ),
        IconButton(
          tooltip: 'Next page',
          onPressed: last < total ? () => onPage(page + 1) : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }
}
