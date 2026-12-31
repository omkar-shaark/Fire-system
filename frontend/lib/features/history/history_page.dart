import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import 'events_tab.dart';
import 'trends_tab.dart';

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context) => const DefaultTabController(
    length: 2,
    child: Column(
      children: [
        TabBar(
          dividerColor: Tokens.border,
          labelColor: Tokens.text,
          unselectedLabelColor: Tokens.textSecondary,
          tabs: [Tab(text: 'Pressure trends'), Tab(text: 'Equipment events')],
        ),
        Expanded(child: TabBarView(children: [TrendsTab(), EventsTab()])),
      ],
    ),
  );
}
