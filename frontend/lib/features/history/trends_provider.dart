import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/providers.dart';
import '../../shared/models/history.dart';
import '../auth/auth_controller.dart';
import '../dashboard/live_dashboard.dart';

enum TrendPreset {
  day('Last 24 hours', '24 h', Duration(hours: 24)),
  week('Last 7 days', '7 d', Duration(days: 7)),
  month('Last 30 days', '30 d', Duration(days: 30));

  const TrendPreset(this.label, this.short, this.duration);

  final String label;
  final String short;
  final Duration duration;
}

typedef TrendQuery = ({TrendPreset? preset, DateTimeRange? range, String sensorIds});

final trendsProvider = FutureProvider.autoDispose.family<Trends, TrendQuery>((ref, query) async {
  final site = ref.watch(currentSiteProvider);
  final clock = ref.watch(siteClockProvider);
  if (query.preset != null) {
    // Screens stay open for days, so keep a rolling period rolling.
    final refresh = Timer(const Duration(minutes: 5), ref.invalidateSelf);
    ref.onDispose(refresh.cancel);
  }
  final now = DateTime.now().toUtc();
  final DateTime from;
  final DateTime to;
  if (query.range case final range?) {
    from = clock.startOfDay(range.start);
    final end = clock.startOfDay(range.end).add(const Duration(days: 1));
    to = end.isAfter(now) ? now : end;
  } else {
    from = now.subtract(query.preset!.duration);
    to = now;
  }
  return Trends.fromJson(
    await ref
        .watch(apiClientProvider)
        .get(
          'sites/${site!.id}/telemetry',
          query: {
            'sensorIds': query.sensorIds,
            'from': from.toIso8601String(),
            'to': to.toIso8601String(),
          },
        ),
  );
}, retry: (_, _) => null);
