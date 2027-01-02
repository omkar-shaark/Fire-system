import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/labels.dart';
import '../../core/theme/layout.dart';
import '../../shared/models/dashboard.dart';
import '../../shared/models/enums.dart';
import '../../shared/models/history.dart';
import '../../shared/widgets/panel.dart';
import '../../shared/widgets/skeleton.dart';
import '../../shared/widgets/state_views.dart';
import '../history/trend_chart.dart';
import '../history/trends_provider.dart';
import 'live_dashboard.dart';

/// Every zone pressure over a recent period.
class PressurePanel extends ConsumerStatefulWidget {
  const PressurePanel({super.key, required this.sensors});

  /// The pressure sensors of a site. Lines are styled as on the History page.
  static List<Sensor> sensorsOf(Dashboard dashboard) =>
      dashboard.allSensors.where((sensor) => sensor.metric == MetricType.pressure).toList();

  final List<Sensor> sensors;

  @override
  ConsumerState<PressurePanel> createState() => _PressurePanelState();
}

class _PressurePanelState extends ConsumerState<PressurePanel> {
  TrendPreset _preset = TrendPreset.day;
  final _hidden = <String>{};

  @override
  Widget build(BuildContext context) {
    final sensors = widget.sensors;
    final query = (
      preset: _preset,
      range: null,
      sensorIds: sensors.map((sensor) => sensor.id).join(','),
    );
    final result = ref.watch(trendsProvider(query));
    final styles = TrendStyle.forSensors(context, ref.watch(liveDashboardProvider).snapshot!);
    final compact = AppLayout.of(context).isCompact;
    final periods = SegmentedButton<TrendPreset>(
      showSelectedIcon: false,
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(44, 40)),
        padding: WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: compact ? 6 : 12, vertical: 10),
        ),
      ),
      segments: [
        for (final preset in TrendPreset.values)
          ButtonSegment(value: preset, label: Text(preset.short), tooltip: preset.label),
      ],
      selected: {_preset},
      onSelectionChanged: (selection) => setState(() => _preset = selection.first),
    );
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PanelTitle(
            'Pressure history',
            subtitle: compact ? null : 'Averages in bar. Gaps mean no valid reading.',
            trailing: periods,
          ),
          const SizedBox(height: 10),
          TrendLegend(
            sensors: sensors,
            styles: styles,
            hidden: _hidden,
            onToggle:
                (id) => setState(() => _hidden.contains(id) ? _hidden.remove(id) : _hidden.add(id)),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 284,
            child: switch (result) {
              AsyncValue(hasValue: true, :final value?) => TrendPlot(
                trends: value,
                hidden: _hidden,
                styles: styles,
                clock: ref.watch(siteClockProvider),
              ),
              AsyncValue(hasError: true, :final error) => MessageView.error(
                message: '$error',
                onRetry: () => ref.invalidate(trendsProvider(query)),
              ),
              _ => const SkeletonPulse(
                label: 'Loading pressure history',
                child: Bone(height: 284, radius: 10),
              ),
            },
          ),
        ],
      ),
    );
  }
}

/// A chart, or the reason there is none.
class TrendPlot extends StatelessWidget {
  const TrendPlot({
    super.key,
    required this.trends,
    required this.hidden,
    required this.styles,
    required this.clock,
  });

  final Trends trends;
  final Set<String> hidden;
  final Map<String, TrendStyle> styles;
  final SiteClock clock;

  @override
  Widget build(BuildContext context) {
    final shown = Trends(
      from: trends.from,
      to: trends.to,
      step: trends.step,
      series:
          trends.series
              .where(
                (series) =>
                    !hidden.contains(series.sensorId) && styles.containsKey(series.sensorId),
              )
              .toList(),
    );
    if (shown.series.isEmpty && trends.series.isNotEmpty) {
      return const MessageView(
        icon: Icons.show_chart_rounded,
        title: 'Select at least one measurement',
      );
    }
    if (shown.isEmpty) {
      return const MessageView(
        icon: Icons.show_chart_rounded,
        title: 'No pressure history for this period',
        detail: 'Readings appear here once a controller has reported them.',
      );
    }
    return TrendChart(trends: shown, styles: styles, clock: clock);
  }
}
