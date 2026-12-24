import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db.dart';
import '../../data/providers.dart';
import '../../domain/best_set.dart';
import '../../domain/duration_format.dart';
import '../../domain/exercise_metrics.dart';
import '../../domain/set_type.dart';
import '../../domain/units.dart';
import '../progress/progress_prefs.dart';
import '../workout/workout_providers.dart';
import 'exercise_set_type_view.dart';
import '../common/panel.dart';

/// Personal-record dots: a fixed gold, independent of the theme accent.
const prGold = Color(0xFFFFB300);

/// Finished sessions for an exercise; refreshes when workouts or sets change.
final exerciseSessionsProvider = StreamProvider.autoDispose
    .family<List<(DateTime, List<WorkoutSet>)>, String>((ref, exerciseId) {
      final db = ref.watch(databaseProvider);
      final repo = ref.watch(workoutRepoProvider);
      return db
          .customSelect('SELECT 1', readsFrom: {db.workouts, db.workoutSets})
          .watch()
          .asyncMap((_) => repo.sessionsForExercise(exerciseId));
    });

/// Range of the exercise charts (separate from the Progress tab's range).
final exerciseChartRangeProvider = StreamProvider<OverviewPeriod>(
  (ref) => ref
      .watch(settingsRepoProvider)
      .watchChartRange()
      .map(OverviewPeriod.fromName),
);

String _date(DateTime d) => '${d.day}/${d.month}';

class ExerciseProgressChart extends ConsumerStatefulWidget {
  const ExerciseProgressChart({
    required this.exerciseId,
    required this.setType,
    super.key,
  });

  final String exerciseId;
  final SetType setType;

  @override
  ConsumerState<ExerciseProgressChart> createState() =>
      _ExerciseProgressChartState();
}

class _ExerciseProgressChartState extends ConsumerState<ExerciseProgressChart> {
  ExerciseMetric? _chosen;

  String _caption(ExerciseMetric m, WeightUnit unit) => switch (m) {
    ExerciseMetric.heaviest ||
    ExerciseMetric.oneRepMax ||
    ExerciseMetric.bestVolume ||
    ExerciseMetric.bestSet => unit.name,
    ExerciseMetric.lowestAssist => '${unit.name} - lower is better',
    _ => '',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unit = ref.watch(weightUnitProvider).value ?? WeightUnit.kg;
    final period =
        ref.watch(exerciseChartRangeProvider).value ??
        OverviewPeriod.threeMonths;
    final async = ref.watch(exerciseSessionsProvider(widget.exerciseId));
    final load = ref.watch(exerciseLoadProvider(widget.exerciseId));
    final choice = ref.watch(exerciseSetTypeChoiceProvider)[widget.exerciseId];

    return Panel(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: async.when(
          loading: () => const SizedBox(
            height: 120,
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => Text('$e'),
          data: (sessions) {
            final type = viewSetType(widget.setType, sessions, choice);
            final types = setTypesIn(sessions, widget.setType);
            final metrics = metricsFor(type, sessions);
            final metric = metrics.contains(_chosen) ? _chosen! : metrics.first;
            final all = metricPerSession(
              type,
              metric,
              sessions,
              unit: unit,
              load: load,
            );
            final prs = personalRecords(
              all,
              lowerIsBetter: metric.lowerIsBetter,
            );
            final latestIsPr = all.isNotEmpty && prs.contains(all.last);
            final points = withinRange(
              all,
              period.weeks,
              ref.watch(workoutClockProvider)(),
            );
            final caption = _caption(metric, unit);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SetTypeChips(
                  exerciseId: widget.exerciseId,
                  types: types,
                  selected: type,
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final m in metrics)
                      ChoiceChip(
                        label: Text(metricLabel(type, m)),
                        selected: m == metric,
                        onSelected: (_) => setState(() => _chosen = m),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                SegmentedButton<OverviewPeriod>(
                  segments: [
                    for (final p in OverviewPeriod.values)
                      ButtonSegment(value: p, label: Text(p.label)),
                  ],
                  selected: {period},
                  onSelectionChanged: (s) => ref
                      .read(settingsRepoProvider)
                      .setChartRange(s.first.name),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (caption.isNotEmpty)
                      Text(caption, style: theme.textTheme.bodySmall),
                    const Spacer(),
                    if (latestIsPr) ...[
                      const Text('🏅'),
                      const SizedBox(width: 4),
                      Text(
                        'PR',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: prGold,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                if (all.isEmpty)
                  const SizedBox(
                    height: 80,
                    child: Center(child: Text('No history yet')),
                  )
                else if (points.isEmpty)
                  const SizedBox(
                    height: 80,
                    child: Center(child: Text('No sessions in this range')),
                  )
                else if (points.length == 1)
                  SizedBox(
                    height: 80,
                    child: Center(
                      child: Text(
                        '${points.single.label} (${_date(points.single.date)})',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                  )
                else
                  SizedBox(
                    height: 200,
                    child: _Line(
                      points: points,
                      prs: prs,
                      color: theme.colorScheme.primary,
                      timed:
                          metric == ExerciseMetric.longest ||
                          metric == ExerciseMetric.totalTime,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({
    required this.points,
    required this.prs,
    required this.color,
    this.timed = false,
  });

  final List<SessionBest> points;
  final Set<SessionBest> prs;
  final Color color;

  /// Seconds: y-axis ticks read as durations (45 s, 1:30).
  final bool timed;

  @override
  Widget build(BuildContext context) {
    double x(SessionBest b) => b.date.millisecondsSinceEpoch / 86400000.0;
    final minX = x(points.first), maxX = x(points.last);
    final ys = points.map((p) => p.value);
    final minY = ys.reduce((a, b) => a < b ? a : b);
    final maxY = ys.reduce((a, b) => a > b ? a : b);
    final pad = (maxY - minY) == 0 ? 1.0 : (maxY - minY) * 0.15;
    final span = (maxX - minX) <= 0 ? 1.0 : (maxX - minX);
    return LineChart(
      LineChartData(
        minX: minX,
        maxX: maxX,
        minY: minY - pad,
        maxY: maxY + pad,
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) => FlLine(
            color: Theme.of(context).colorScheme.outlineVariant,
            strokeWidth: 1,
          ),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: timed ? 48 : 40,
              getTitlesWidget: timed
                  ? (v, meta) => v == meta.min || v == meta.max
                        ? const SizedBox.shrink()
                        : SideTitleWidget(
                            meta: meta,
                            child: Text(
                              formatDuration(v.round()),
                              style: const TextStyle(fontSize: 10),
                            ),
                          )
                  : (v, meta) => v == meta.min || v == meta.max
                        ? const SizedBox.shrink()
                        : SideTitleWidget(
                            meta: meta,
                            child: Text(
                              meta.formattedValue,
                              style: const TextStyle(fontSize: 10),
                            ),
                          ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: span / 2,
              reservedSize: 28,
              getTitlesWidget: (v, meta) => !_onTick(v, minX, span)
                  ? const SizedBox.shrink()
                  : SideTitleWidget(
                      meta: meta,
                      fitInside: SideTitleFitInsideData.fromTitleMeta(meta),
                      child: Text(
                        _date(
                          DateTime.fromMillisecondsSinceEpoch(
                            (v * 86400000).round(),
                          ),
                        ),
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (spots) => [
              for (final s in spots)
                LineTooltipItem(
                  '${_date(points[s.spotIndex].date)}: '
                  '${points[s.spotIndex].label}',
                  const TextStyle(fontWeight: FontWeight.w600),
                ),
            ],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: [for (final p in points) FlSpot(x(p), p.value)],
            color: color,
            barWidth: 3,
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, _, bar, index) {
                final pr = prs.contains(points[index]);
                return FlDotCirclePainter(
                  radius: pr ? 6 : 4,
                  color: pr ? prGold : bar.color ?? color,
                  strokeWidth: pr ? 1.5 : 0,
                  strokeColor: Colors.white,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Whether [v] is the first, middle or last date tick of a chart that starts
/// at [minX] and spans [span] days; fl_chart adds unevenly spaced edge ticks
/// that would collide with these.
bool _onTick(double v, double minX, double span) {
  final step = span / 2;
  final k = (v - minX) / step;
  return (k - k.round()).abs() < 0.01;
}
