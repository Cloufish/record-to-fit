import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/muscle_volume.dart';
import '../../domain/muscles.dart';
import '../../domain/plan.dart';
import '../../domain/units.dart';
import '../common/body_map.dart';
import '../workout/workout_providers.dart';
import 'bodyweight_hint.dart';
import 'muscle_volume_providers.dart';
import '../common/insets.dart';

enum MusclePeriod {
  thisWeek('This week', 0),
  fourWeeks('Last 4 weeks', 3),
  threeMonths('Last 3 months', 12);

  const MusclePeriod(this.label, this.weeksBack);
  final String label;

  /// Whole weeks before the current one the period starts at.
  final int weeksBack;
}

String muscleLabel(Muscle m) =>
    m.dbName[0].toUpperCase() + m.dbName.substring(1);

String _sets(double v) {
  final s = v == v.roundToDouble()
      ? v.round().toString()
      : v.toStringAsFixed(1);
  return '$s ${v == 1 ? 'set' : 'sets'}';
}

/// Volume per muscle for a period: kg and sets bars scaled to the top muscle.
class MuscleVolumeScreen extends ConsumerStatefulWidget {
  const MuscleVolumeScreen({super.key, this.weekStart});

  /// Monday of a single week to show instead of the period selector.
  final DateTime? weekStart;

  @override
  ConsumerState<MuscleVolumeScreen> createState() => _MuscleVolumeScreenState();
}

class _MuscleVolumeScreenState extends ConsumerState<MuscleVolumeScreen> {
  MusclePeriod _period = MusclePeriod.thisWeek;

  @override
  Widget build(BuildContext context) {
    final unit = ref.watch(weightUnitProvider).value ?? WeightUnit.kg;
    final thisWeek = mondayOf(ref.watch(workoutClockProvider)());
    final week = widget.weekStart;
    final range = week != null
        ? (week, addDays(week, 7))
        : (addDays(thisWeek, -7 * _period.weeksBack), addDays(thisWeek, 7));
    final sets = ref.watch(rangeSetsProvider(range));

    return Scaffold(
      appBar: AppBar(title: const Text('Muscle volume')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: week != null
                ? Text(
                    'Week of ${week.day}/${week.month}',
                    style: Theme.of(context).textTheme.titleMedium,
                  )
                : SegmentedButton<MusclePeriod>(
                    segments: [
                      for (final p in MusclePeriod.values)
                        ButtonSegment(value: p, label: Text(p.label)),
                    ],
                    selected: {_period},
                    onSelectionChanged: (s) =>
                        setState(() => _period = s.first),
                  ),
          ),
          Expanded(
            child: sets.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('$e')),
              data: (data) => Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: BodyWeightHint(sets: data),
                  ),
                  Expanded(
                    child: _List(totals: muscleTotals(data), unit: unit),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _List extends StatelessWidget {
  const _List({required this.totals, required this.unit});

  final Map<Muscle, MuscleTotals> totals;
  final WeightUnit unit;

  @override
  Widget build(BuildContext context) {
    if (totals.isEmpty) {
      return const Center(child: Text('No sets logged in this period'));
    }
    final rows = totals.entries.toList()
      ..sort((a, b) {
        final byKg = b.value.kg.compareTo(a.value.kg);
        return byKg != 0 ? byKg : b.value.sets.compareTo(a.value.sets);
      });
    final maxKg = rows.map((e) => e.value.kg).reduce((a, b) => a > b ? a : b);
    final maxSets = rows
        .map((e) => e.value.sets)
        .reduce((a, b) => a > b ? a : b);
    double frac(double v, double max) => max <= 0 ? 0 : (v / max).clamp(0, 1);
    final theme = Theme.of(context);

    return ListView(
      padding: withBottomInset(context, EdgeInsets.zero),
      children: [
        for (final e in rows)
          InkWell(
            key: Key('muscle-row-${e.key.name}'),
            onTap: () => _showBreakdown(context, e.key, e.value),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  BodyMap(side: sideFor(e.key), highlight: e.key, height: 56),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          muscleLabel(e.key),
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: LinearProgressIndicator(
                                key: Key('kg-bar-${e.key.name}'),
                                value: frac(e.value.kg, maxKg),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 80,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(formatVolume(e.value.kg, unit)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: LinearProgressIndicator(
                                key: Key('sets-bar-${e.key.name}'),
                                value: frac(e.value.sets, maxSets),
                                color: theme.colorScheme.tertiary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 80,
                              child: Text(
                                _sets(e.value.sets),
                                textAlign: TextAlign.end,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  void _showBreakdown(BuildContext context, Muscle m, MuscleTotals t) {
    final items = t.byExercise.entries.toList()
      ..sort((a, b) {
        final byKg = b.value.kg.compareTo(a.value.kg);
        return byKg != 0 ? byKg : b.value.sets.compareTo(a.value.sets);
      });
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(muscleLabel(m)),
              subtitle: const Text('Exercises (secondary muscles count half)'),
            ),
            for (final e in items)
              ListTile(
                title: Text(e.key),
                trailing: Text(
                  '${formatVolume(e.value.kg, unit)} · ${_sets(e.value.sets)}',
                ),
              ),
          ],
        ),
      ),
    );
  }
}
