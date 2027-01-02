import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/panel_controller.dart';
import 'theme.dart';

/// The overall state in words and color. Mobile and desktop lay it out
/// differently but always say the same thing.
class PanelStatus {
  const PanelStatus._({
    required this.color,
    required this.headline,
    required this.detail,
    required this.inContact,
    required this.faults,
    required this.updated,
  });

  factory PanelStatus.of(Panel? panel, LinkStatus link, String? error) {
    final faults = panel?.faults ?? const <Fault>[];
    final online = panel?.online ?? false;
    final inContact = link == LinkStatus.live && online;
    final updatedAt = panel?.updatedAt;
    final (color, headline, detail) = switch (link) {
      LinkStatus.checking => (Tones.bandNormal, 'Checking the panel…', null),
      LinkStatus.lost => (
        Tones.bandNoContact,
        'No live data',
        '${error ?? 'Cannot reach the server.'} Trying again.',
      ),
      LinkStatus.live when panel == null || !online => (
        Tones.bandNoContact,
        'Fire panel offline',
        'The server is not hearing from the panel. Check the panel on site.',
      ),
      LinkStatus.live => (
        faults.isEmpty ? Tones.bandNormal : Tones.bandFault,
        switch (faults.length) {
          0 => 'No active faults',
          1 => '1 active fault',
          final count => '$count active faults',
        },
        _pumps(panel),
      ),
    };
    return PanelStatus._(
      color: color,
      headline: headline,
      detail: detail,
      inContact: inContact,
      faults: faults,
      updated: updatedAt == null
          ? null
          : '${inContact ? 'Live, updated' : 'Last update'} ${clock(updatedAt, seconds: true)}',
    );
  }

  final Color color;
  final String headline;
  final String? detail;
  final bool inContact;
  final List<Fault> faults;
  final String? updated;

  static String? _pumps(Panel? panel) {
    if (panel == null) return null;
    final unknown = panel.count(PumpState.unknown);
    return [
      '${panel.count(PumpState.running)} of ${panel.pumpCount} pumps running',
      if (unknown > 0) '$unknown not reporting',
    ].join(', ');
  }
}

/// The open faults, for use on the colored status area.
class FaultList extends StatelessWidget {
  const FaultList(this.status, {super.key});

  final PanelStatus status;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (!status.inContact) const Text('Active at the last update:'),
      for (final fault in status.faults)
        MergeSemantics(
          child: Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0x33000000),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(fault.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                if (_where(fault) case final where when where.isNotEmpty)
                  Text(where, style: const TextStyle(fontSize: 16)),
              ],
            ),
          ),
        ),
    ],
  );

  static String _where(Fault fault) => [
    if (fault.place.isNotEmpty) fault.place,
    if (fault.since != null) 'since ${clock(fault.since!)}',
  ].join(', ');
}

/// A system's name, with its own fault count while the panel is in contact.
class SystemTitle extends StatelessWidget {
  const SystemTitle(this.name, {super.key, required this.faults});

  final String name;

  /// Null when it cannot be known.
  final int? faults;

  @override
  Widget build(BuildContext context) {
    final tones = context.tones;
    final faults = this.faults;
    final color = faults == 0 ? tones.muted : tones.fault;
    return Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              name,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, height: 1.25),
            ),
          ),
        ),
        if (faults != null) ...[
          Icon(
            faults == 0 ? Icons.check_circle_outline : Icons.warning_rounded,
            size: 18,
            color: color,
          ),
          const SizedBox(width: 6),
          Text(
            switch (faults) {
              0 => 'No faults',
              1 => '1 fault',
              _ => '$faults faults',
            },
            style: TextStyle(color: color, fontWeight: FontWeight.w500),
          ),
        ],
      ],
    );
  }
}

/// "16:13", with the date in front when it was not today.
String clock(DateTime time, {bool seconds = false}) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec', //
  ];
  String two(int value) => value.toString().padLeft(2, '0');
  final text = [two(time.hour), two(time.minute), if (seconds) two(time.second)].join(':');
  final now = DateTime.now();
  final today = time.year == now.year && time.month == now.month && time.day == now.day;
  return today ? text : '${time.day} ${months[time.month - 1]}, $text';
}
