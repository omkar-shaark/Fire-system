import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/labels.dart';
import '../../core/network/providers.dart';
import '../../core/theme/tokens.dart';
import '../../shared/models/dashboard.dart';
import '../../shared/models/enums.dart';
import '../../shared/models/history.dart';
import '../../shared/widgets/date_range_filter.dart';
import '../../shared/widgets/page_body.dart';
import '../../shared/widgets/panel.dart';
import '../../shared/widgets/state_views.dart';
import '../auth/auth_controller.dart';
import '../dashboard/live_dashboard.dart';
import 'trend_chart.dart';

enum _Preset {
  day('Last 24 hours', Duration(hours: 24)),
  week('Last 7 days', Duration(days: 7)),
  month('Last 30 days', Duration(days: 30));

  const _Preset(this.label, this.duration);

  final String label;
  final Duration duration;
}

typedef _Query = ({_Preset? preset, DateTimeRange? range, String sensorIds});

final _trendsProvider = FutureProvider.autoDispose.family<Trends, _Query>((ref, query) async {
  final site = ref.watch(currentSiteProvider);
  final clock = ref.watch(siteClockProvider);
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
    await ref.watch(apiClientProvider).get(
      'sites/${site!.id}/telemetry',
      query: {
        'sensorIds': query.sensorIds,
        'from': from.toIso8601String(),
        'to': to.toIso8601String(),
      },
    ),
  );
}, retry: (_, _) => null);

class TrendsTab extends ConsumerStatefulWidget {
  const TrendsTab({super.key});

  @override
  ConsumerState<TrendsTab> createState() => _TrendsTabState();
}

class _TrendsTabState extends ConsumerState<TrendsTab> {
  _Preset? _preset = _Preset.day;
  DateTimeRange? _range;

  /// Sensors switched off, so that newly configured ones start switched on.
  final _hidden = <String>{};

  Future<void> _pickRange(DateTime today) async {
    final range = await pickDateRange(context, today: today, current: _range);
    if (range == null || !mounted) return;
    setState(() {
      _range = range;
      _preset = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final live = ref.watch(liveDashboardProvider);
    final clock = ref.watch(siteClockProvider);
    final snapshot = live.snapshot;
    if (snapshot == null) {
      return live.error == null
          ? const LoadingView()
          : MessageView.error(
              message: live.error!,
              onRetry: ref.read(liveDashboardProvider.notifier).retryNow,
            );
    }
    final sensors = snapshot.allSensors
        .where((sensor) => sensor.metric == MetricType.pressure)
        .toList();
    if (sensors.isEmpty) {
      return const MessageView(
        icon: Icons.speed,
        title: 'No pressure sensors are configured for this site',
      );
    }
    final styles = {
      for (final (index, sensor) in sensors.indexed) sensor.id: TrendStyle.forIndex(index),
    };
    final visible = sensors.where((sensor) => !_hidden.contains(sensor.id)).toList();
    // Load everything once; switching a line off needs no new request.
    final query = (
      preset: _preset,
      range: _range,
      sensorIds: sensors.map((sensor) => sensor.id).join(','),
    );
    final result = ref.watch(_trendsProvider(query));

    return PageBody(
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final preset in _Preset.values)
              ChoiceChip(
                label: Text(preset.label),
                selected: _preset == preset,
                onSelected: (_) => setState(() {
                  _preset = preset;
                  _range = null;
                }),
              ),
            ChoiceChip(
              avatar: const Icon(Icons.date_range_outlined, size: 18),
              label: Text(_range == null ? 'Custom dates' : formatRange(_range!)),
              selected: _range != null,
              showCheckmark: false,
              onSelected: (_) => _pickRange(clock.toSite(DateTime.now())),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final sensor in sensors)
              _SensorToggle(
                sensor: sensor,
                style: styles[sensor.id]!,
                selected: !_hidden.contains(sensor.id),
                onChanged: (on) => setState(
                  () => on ? _hidden.remove(sensor.id) : _hidden.add(sensor.id),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Panel(
          padding: const EdgeInsets.fromLTRB(8, 20, 20, 12),
          child: SizedBox(
            height: 320,
            child: switch (result) {
              AsyncValue(hasError: true, :final error) => MessageView.error(
                message: '$error',
                onRetry: () => ref.invalidate(_trendsProvider(query)),
              ),
              AsyncValue(hasValue: true, :final value?) => _chart(value, visible, styles, clock),
              _ => const LoadingView(label: 'Loading pressure history'),
            },
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Each point averages the valid readings in its interval. Gaps mean that no valid '
          'reading was received. Times are in ${ref.watch(currentSiteProvider)?.timezone}.',
          style: const TextStyle(color: Tokens.textSecondary, fontSize: 13.5),
        ),
      ],
    );
  }

  Widget _chart(
    Trends trends,
    List<Sensor> visible,
    Map<String, TrendStyle> styles,
    SiteClock clock,
  ) {
    if (visible.isEmpty) {
      return const MessageView(icon: Icons.show_chart, title: 'Select at least one measurement');
    }
    final ids = {for (final sensor in visible) sensor.id};
    final shown = Trends(
      from: trends.from,
      to: trends.to,
      step: trends.step,
      series: trends.series.where((series) => ids.contains(series.sensorId)).toList(),
    );
    return shown.isEmpty
        ? const MessageView(
            icon: Icons.show_chart,
            title: 'No pressure history for this period',
            detail: 'Readings appear here once a controller has reported them.',
          )
        : TrendChart(trends: shown, styles: styles, clock: clock);
  }
}

class _SensorToggle extends StatelessWidget {
  const _SensorToggle({
    required this.sensor,
    required this.style,
    required this.selected,
    required this.onChanged,
  });

  final Sensor sensor;
  final TrendStyle style;
  final bool selected;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => FilterChip(
    avatar: TrendKey(style: style),
    showCheckmark: false,
    label: Text(sensor.name.replaceAll(' Pressure', '')),
    selected: selected,
    onSelected: onChanged,
    tooltip: selected ? 'Hide this line' : 'Show this line',
  );
}
