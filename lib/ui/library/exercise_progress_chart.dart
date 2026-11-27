import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db.dart';
import '../../data/providers.dart';
import '../../domain/best_set.dart';
import '../../domain/duration_format.dart';
import '../../domain/set_type.dart';
import '../../domain/units.dart';
import '../workout/workout_providers.dart';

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

enum _Metric { best, e1rm }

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
  _Metric _metric = _Metric.best;

  String _title(SetType t, _Metric m, WeightUnit unit) => switch (t) {
    SetType.weightReps =>
      m == _Metric.best
          ? 'Best weight (${unit.name})'
          : 'Est. 1RM (${unit.name})',
    SetType.bodyweightReps => 'Most reps',
    SetType.assisted => 'Assistance (${unit.name}) - lower is better',
    SetType.timed => 'Longest time',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unit = ref.watch(weightUnitProvider).value ?? WeightUnit.kg;
    final async = ref.watch(exerciseSessionsProvider(widget.exerciseId));
    final type = widget.setType;
    final useE1rm = type == SetType.weightReps && _metric == _Metric.e1rm;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: async.when(
          loading: () => const SizedBox(
            height: 120,
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => Text('$e'),
          data: (sessions) {
            final points = useE1rm
                ? e1rmPerSession(sessions, unit: unit)
                : bestPerSession(type, sessions, unit: unit);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _title(type, _metric, unit),
                  style: theme.textTheme.titleSmall,
                ),
                if (type == SetType.weightReps) ...[
                  const SizedBox(height: 8),
                  SegmentedButton<_Metric>(
                    segments: const [
                      ButtonSegment(
                        value: _Metric.best,
                        label: Text('Best weight'),
                      ),
                      ButtonSegment(
                        value: _Metric.e1rm,
                        label: Text('Est. 1RM'),
                      ),
                    ],
                    selected: {_metric},
                    onSelectionChanged: (s) =>
                        setState(() => _metric = s.first),
                  ),
                ],
                const SizedBox(height: 12),
                if (points.isEmpty)
                  const SizedBox(
                    height: 80,
                    child: Center(child: Text('No history yet')),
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
                      color: theme.colorScheme.primary,
                      timed: type == SetType.timed,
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
  const _Line({required this.points, required this.color, this.timed = false});

  final List<SessionBest> points;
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
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: timed ? 48 : 40,
              getTitlesWidget: timed
                  ? (v, meta) => SideTitleWidget(
                      meta: meta,
                      child: Text(
                        formatDuration(v.round()),
                        style: const TextStyle(fontSize: 10),
                      ),
                    )
                  : (v, meta) => SideTitleWidget(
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
              getTitlesWidget: (v, meta) => SideTitleWidget(
                meta: meta,
                child: Text(
                  _date(
                    DateTime.fromMillisecondsSinceEpoch((v * 86400000).round()),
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
            dotData: const FlDotData(show: true),
          ),
        ],
      ),
    );
  }
}
