import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/layout.dart';
import '../../core/theme/palette.dart';
import '../../shared/widgets/page_body.dart';
import 'events_tab.dart';
import 'trends_tab.dart';

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final layout = AppLayout.of(context);
    final events = GoRouterState.of(context).uri.queryParameters['tab'] == 'events';
    return DefaultTabController(
      // Following a link to the other tab starts afresh on that tab.
      key: ValueKey(events),
      length: 2,
      initialIndex: events ? 1 : 0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: context.palette.sidebar,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(layout.gutter, 14, layout.gutter, 4),
                  child: const PageHeading(
                    'History',
                    detail: 'Recorded pressures and equipment events',
                  ),
                ),
                TabBar(
                  isScrollable: !layout.isCompact,
                  tabAlignment: layout.isCompact ? TabAlignment.fill : TabAlignment.start,
                  padding: EdgeInsets.symmetric(horizontal: layout.isCompact ? 0 : 4),
                  dividerColor: context.palette.border,
                  labelColor: context.palette.text,
                  unselectedLabelColor: context.palette.textSecondary,
                  labelStyle: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                  tabs: const [Tab(text: 'Pressure trends'), Tab(text: 'Equipment events')],
                ),
              ],
            ),
          ),
          const Expanded(child: TabBarView(children: [TrendsTab(), EventsTab()])),
        ],
      ),
    );
  }
}
