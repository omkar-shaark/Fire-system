import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/labels.dart';
import '../../core/theme/tokens.dart';
import '../../shared/models/dashboard.dart';
import '../../shared/models/enums.dart';

/// One plain answer to "is anything wrong?". The worst condition wins, and
/// green is shown only while the controller is actually reporting.
class OverallStatus extends StatelessWidget {
  const OverallStatus({super.key, required this.dashboard, required this.clock});

  final Dashboard dashboard;
  final SiteClock clock;

  @override
  Widget build(BuildContext context) {
    final faults = dashboard.activeFaultCount;
    final faultText = faults == 1 ? '1 active fault' : '$faults active faults';
    final online = dashboard.connectivity == Connectivity.online;
    final seen = dashboard.controllers.map((c) => c.lastSeenAt).nonNulls.fold<DateTime?>(
      null,
      (latest, time) => latest == null || time.isAfter(latest) ? time : latest,
    );
    final (color, icon, title) = !online
        ? (
            Tokens.warning,
            Icons.sensors_off,
            dashboard.connectivity == Connectivity.offline
                ? 'Controller offline'
                : 'Status unknown',
          )
        : faults > 0
        ? (Tokens.fault, Icons.warning_amber_rounded, faultText)
        : (Tokens.running, Icons.check_circle_outline, 'No faults reported');
    final lines = [
      if (!online) 'The current state of the equipment is not known.',
      if (!online && faults > 0) '$faultText.',
      if (online) '${dashboard.runningCount ?? 0} of ${dashboard.equipmentCount} running',
      'Last update ${clock.format(seen, online ? 'HH:mm:ss' : 'HH:mm:ss, d MMM')}',
    ];
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(Tokens.radius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: faults > 0 ? () => context.go('/faults') : null,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Icon(icon, color: Tokens.onStrong, size: 42),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Tokens.onStrong,
                        fontSize: 23,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    for (final line in lines)
                      Text(
                        line,
                        style: const TextStyle(color: Tokens.onStrong, fontSize: 15.5),
                      ),
                  ],
                ),
              ),
              if (faults > 0) const Icon(Icons.chevron_right, color: Tokens.onStrong),
            ],
          ),
        ),
      ),
    );
  }
}
