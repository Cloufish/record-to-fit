import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db.dart';
import '../../data/providers.dart';
import '../../domain/muscle_volume.dart';
import '../../domain/plan.dart';
import '../../domain/units.dart';
import '../common/body_map.dart';
import '../workout/workout_providers.dart';
import 'bodyweight_hint.dart';
import 'muscle_volume_providers.dart';
import 'muscle_volume_screen.dart';
import 'progress_prefs.dart';
import 'streak_heatmap.dart';
import '../common/insets.dart';

export 'progress_prefs.dart' show OverviewPeriod;

enum OverviewMetric {
  volume('Volume'),
  duration('Duration'),
  workouts('Workouts');

  const OverviewMetric(this.label);
  final String label;
}

String _hmm(int seconds) {
  final m = (seconds / 60).round();
  return '${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}';
}

String _compact(double v) => v >= 1000
    ? '${(v / 1000).toStringAsFixed(v % 1000 == 0 ? 0 : 1)}k'
    : '${v.round()}';

/// Weekly training volume, duration or workout count, plus this week's
/// muscle heat map.
class OverviewScreen extends ConsumerStatefulWidget {
  const OverviewScreen({super.key});

  @override
  ConsumerState<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends ConsumerState<OverviewScreen> {
  OverviewPeriod get _period => ref.read(progressRangeProvider);
  OverviewMetric _metric = OverviewMetric.volume;

  /// Monday of the tapped past week; null means the current week. In memory
  /// only, so reopening the screen starts on this week.
  DateTime? _selectedWeek;

  double _value(WeekBucket b, WeightUnit unit) => switch (_metric) {
    OverviewMetric.volume => toDisplay(b.volumeKg, unit),
    OverviewMetric.duration => b.durationSeconds / 60,
    OverviewMetric.workouts => b.workouts.toDouble(),
  };

  String _text(WeekBucket b, WeightUnit unit) => switch (_metric) {
    OverviewMetric.volume => formatVolume(b.volumeKg, unit),
    OverviewMetric.duration => _hmm(b.durationSeconds),
    OverviewMetric.workouts => '${b.workouts}',
  };

  @override
  Widget build(BuildContext context) {
    final unit = ref.watch(weightUnitProvider).value ?? WeightUnit.kg;
    ref.watch(progressRangeProvider);
    final now = ref.watch(workoutClockProvider)();
    final thisWeek = mondayOf(now);
    final weeks = _period.weeks;
    final from = weeks == null
        ? DateTime(2000)
        : addDays(thisWeek, -7 * (weeks - 1));
    final to = addDays(thisWeek, 7);
    final sets = ref.watch(rangeSetsProvider((from, to)));
    final workouts = ref.watch(rangeWorkoutsProvider((from, to)));
    // A selection the range no longer reaches falls back to this week.
    final picked = _selectedWeek;
    final selected =
        picked != null && !picked.isBefore(from) && picked != thisWeek
        ? picked
        : null;
    if (picked != null && selected == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _selectedWeek == picked) {
          setState(() => _selectedWeek = null);
        }
      });
    }
    final weekStart = selected ?? thisWeek;
    final week = ref.watch(
      rangeSetsProvider((weekStart, addDays(weekStart, 7))),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Overview')),
      body: sets.hasValue && workouts.hasValue && week.hasValue
          ? _body(
              context,
              unit,
              thisWeek,
              weekStart,
              from,
              to,
              sets.value!,
              workouts.value!,
              week.value!,
            )
          : const Center(child: CircularProgressIndicator()),
    );
  }

  Widget _body(
    BuildContext context,
    WeightUnit unit,
    DateTime thisWeek,
    DateTime weekStart,
    DateTime from,
    DateTime to,
    List<MuscleSet> sets,
    List<Workout> workouts,
    List<MuscleSet> weekSets,
  ) {
    var buckets = weeklyBuckets(
      sets: sets,
      workouts: workouts,
      from: from,
      to: to.subtract(const Duration(days: 1)),
    );
    if (_period == OverviewPeriod.all) {
      var first = buckets.indexWhere(
        (b) => b.volumeKg > 0 || b.workouts > 0 || b.durationSeconds > 0,
      );
      if (first < 0) first = buckets.length - 1;
      // Never trim away the selected week, even when it is empty.
      final picked = buckets.indexWhere((b) => b.weekStart == weekStart);
      if (picked >= 0 && picked < first) first = picked;
      buckets = buckets.sublist(first);
    }
    final isThisWeek = weekStart == thisWeek;
    final selectedIndex = buckets.indexWhere((b) => b.weekStart == weekStart);
    final current =
        buckets[selectedIndex < 0 ? buckets.length - 1 : selectedIndex];
    final weekLabel = isThisWeek
        ? 'This week'
        : 'Week of ${weekStart.day}/${weekStart.month}';
    final theme = Theme.of(context);
    final totals = muscleTotals(weekSets);
    var intensity = normalizedIntensity({
      for (final e in totals.entries) e.key: e.value.kg,
    });
    if (intensity.isEmpty) {
      // Bodyweight-only week: shade by sets instead.
      intensity = normalizedIntensity({
        for (final e in totals.entries) e.key: e.value.sets,
      });
    }
    void openMuscles() => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            MuscleVolumeScreen(weekStart: isThisWeek ? null : weekStart),
      ),
    );

    return ListView(
      padding: withBottomInset(context, const EdgeInsets.all(16)),
      children: [
        const StreakHeatmap(),
        const SizedBox(height: 24),
        SegmentedButton<OverviewPeriod>(
          segments: [
            for (final p in OverviewPeriod.values)
              ButtonSegment(value: p, label: Text(p.label)),
          ],
          selected: {_period},
          onSelectionChanged: (s) =>
              ref.read(settingsRepoProvider).setProgressRange(s.first.name),
        ),
        const SizedBox(height: 8),
        SegmentedButton<OverviewMetric>(
          segments: [
            for (final m in OverviewMetric.values)
              ButtonSegment(value: m, label: Text(m.label)),
          ],
          selected: {_metric},
          onSelectionChanged: (s) => setState(() => _metric = s.first),
        ),
        const SizedBox(height: 16),
        BodyWeightHint(sets: sets),
        Row(
          children: [
            Expanded(child: Text(weekLabel, style: theme.textTheme.labelLarge)),
            if (!isThisWeek)
              ActionChip(
                label: const Text('Back to this week'),
                onPressed: () => setState(() => _selectedWeek = null),
              ),
          ],
        ),
        Text(
          _text(current, unit),
          key: const Key('overview-header'),
          style: theme.textTheme.headlineMedium,
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 220,
          child: _Bars(
            buckets: buckets,
            valueOf: (b) => _value(b, unit),
            textOf: (b) => _text(b, unit),
            color: theme.colorScheme.primary,
            dim: theme.colorScheme.primary.withValues(alpha: 0.45),
            wholeNumbers: _metric == OverviewMetric.workouts,
            selectedIndex: selectedIndex < 0
                ? buckets.length - 1
                : selectedIndex,
            onSelect: (i) => setState(() {
              final w = buckets[i].weekStart;
              _selectedWeek = w == thisWeek ? null : w;
            }),
          ),
        ),
        const SizedBox(height: 24),
        Text('$weekLabel by muscle', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        InkWell(
          onTap: openMuscles,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              BodyMap(side: BodySide.front, intensity: intensity),
              BodyMap(side: BodySide.back, intensity: intensity),
            ],
          ),
        ),
        TextButton(onPressed: openMuscles, child: const Text('Muscle volume')),
      ],
    );
  }
}

class _Bars extends StatelessWidget {
  const _Bars({
    required this.buckets,
    required this.valueOf,
    required this.textOf,
    required this.color,
    required this.dim,
    required this.selectedIndex,
    required this.onSelect,
    this.wholeNumbers = false,
  });

  /// The bar shown in the primary colour; the current week is outlined when
  /// another week is selected so the two stay distinguishable.
  final int selectedIndex;
  final void Function(int index) onSelect;

  final List<WeekBucket> buckets;
  final double Function(WeekBucket) valueOf;
  final String Function(WeekBucket) textOf;
  final Color color;
  final Color dim;

  /// Integer axis ticks (counts), so fractional steps never repeat labels.
  final bool wholeNumbers;

  @override
  Widget build(BuildContext context) {
    final step = (buckets.length / 5).ceil().clamp(1, 1000);
    final last = buckets.length - 1;
    final top = buckets.map(valueOf).fold<double>(0, (a, b) => a > b ? a : b);
    final rawTick = (top / 5).ceilToDouble();
    final tickInterval = rawTick < 1 ? 1.0 : rawTick;
    return BarChart(
      BarChartData(
        borderData: FlBorderData(show: false),
        gridData: const FlGridData(drawVerticalLine: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              interval: wholeNumbers ? tickInterval : null,
              getTitlesWidget: (v, meta) => SideTitleWidget(
                meta: meta,
                child: Text(_compact(v), style: const TextStyle(fontSize: 10)),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              interval: 1,
              getTitlesWidget: (v, meta) {
                final i = v.toInt();
                if (i < 0 || i > last || (last - i) % step != 0) {
                  return const SizedBox.shrink();
                }
                final d = buckets[i].weekStart;
                return SideTitleWidget(
                  meta: meta,
                  child: Text(
                    '${d.day}/${d.month}',
                    style: const TextStyle(fontSize: 10),
                  ),
                );
              },
            ),
          ),
        ),
        barTouchData: BarTouchData(
          // Tapping above a short bar still counts as tapping its week.
          touchExtraThreshold: const EdgeInsets.fromLTRB(4, 400, 4, 4),
          touchCallback: (event, response) {
            final spot = response?.spot;
            if (event is FlTapUpEvent && spot != null) {
              onSelect(spot.touchedBarGroupIndex);
            }
          },
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, _, rod, _) {
              final b = buckets[group.x];
              return BarTooltipItem(
                'Week of ${b.weekStart.day}/${b.weekStart.month}\n${textOf(b)}',
                const TextStyle(fontWeight: FontWeight.w600),
              );
            },
          ),
        ),
        barGroups: [
          for (var i = 0; i < buckets.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: valueOf(buckets[i]),
                  color: i == selectedIndex ? color : dim,
                  width: buckets.length > 30 ? 4 : 10,
                  borderSide: i == last && i != selectedIndex
                      ? BorderSide(color: color, width: 1.5)
                      : BorderSide.none,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(3),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
