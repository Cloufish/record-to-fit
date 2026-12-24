import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/workout_summary_loader.dart';
import '../../domain/muscle_volume.dart' show mondayOf;
import '../../domain/plan.dart';
import '../../domain/units.dart';
import '../../domain/week_compare.dart';
import '../type.dart';
import '../workout/workout_providers.dart';
import 'muscle_volume_providers.dart';

/// This week so far against all of last week, live.
final weekCompareProvider =
    Provider.autoDispose<AsyncValue<(WeekTotals, WeekTotals)>>((ref) {
      final now = ref.watch(workoutClockProvider)();
      final monday = mondayOf(now);
      final range = (addDays(monday, -7), addDays(monday, 7));
      final sets = ref.watch(rangeSetsProvider(range));
      final workouts = ref.watch(rangeWorkoutsProvider(range));
      if (sets.hasError) return AsyncError(sets.error!, sets.stackTrace!);
      if (workouts.hasError) {
        return AsyncError(workouts.error!, workouts.stackTrace!);
      }
      final s = sets.value;
      final w = workouts.value;
      if (s == null || w == null) return const AsyncLoading();
      return AsyncData(compareWeeks(sets: s, workouts: w, now: now));
    });

/// Records still standing from the last 30 days, newest first.
final recentRecordsProvider = FutureProvider.autoDispose<List<DatedRecord>>((
  ref,
) async {
  final today = dayOf(ref.watch(workoutClockProvider)());
  final range = (addDays(today, -30), addDays(today, 1));
  // Re-runs whenever a workout in the range changes.
  await ref.watch(rangeWorkoutsProvider(range).future);
  final unit = await ref.watch(weightUnitProvider.future);
  return loadRecentRecords(
    ref.read(workoutRepoProvider),
    range.$1,
    range.$2,
    unit: unit,
  );
});

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// "Today", "Yesterday" or "8 Dec".
String recordDayLabel(DateTime d, DateTime now) {
  final days = dayOf(now).difference(dayOf(d)).inDays;
  if (days == 0) return 'Today';
  if (days == 1) return 'Yesterday';
  return '${d.day} ${_months[d.month - 1]}';
}

BoxDecoration _panel(ColorScheme scheme) => BoxDecoration(
  color: scheme.surfaceContainerLow,
  borderRadius: BorderRadius.circular(18),
  border: Border.all(color: scheme.outlineVariant),
);

Widget _heading(BuildContext context, String text) => Text(
  text,
  style: vary(Theme.of(context).textTheme.titleMedium, weight: 680),
);

/// Workouts, sets and volume this week, each with last week's figure.
class ThisWeekCard extends ConsumerWidget {
  const ThisWeekCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weeks = ref.watch(weekCompareProvider).value;
    final unit = ref.watch(weightUnitProvider).value ?? WeightUnit.kg;
    if (weeks == null) return const SizedBox.shrink();
    final (now, last) = weeks;
    final scheme = Theme.of(context).colorScheme;
    String volume(double kg) {
      final v = formatVolume(kg, unit);
      return v.substring(0, v.lastIndexOf(' '));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(context, 'This week'),
        const SizedBox(height: 8),
        Container(
          key: const Key('this-week'),
          decoration: _panel(scheme),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 4,
                child: _WeekStat(
                  key: const Key('this-week-workouts'),
                  value: '${now.workouts}',
                  unit: now.workouts == 1 ? 'workout' : 'workouts',
                  last: '${last.workouts}',
                ),
              ),
              Expanded(
                flex: 4,
                child: _WeekStat(
                  key: const Key('this-week-sets'),
                  value: '${now.sets}',
                  unit: now.sets == 1 ? 'set' : 'sets',
                  last: '${last.sets}',
                ),
              ),
              Expanded(
                flex: 5,
                child: _WeekStat(
                  key: const Key('this-week-volume'),
                  value: volume(now.volumeKg),
                  unit: unit.name,
                  last: volume(last.volumeKg),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _WeekStat extends StatelessWidget {
  const _WeekStat({
    super.key,
    required this.value,
    required this.unit,
    required this.last,
  });

  final String value;
  final String unit;
  final String last;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = scheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: numeralStyle(34, color: scheme.onSurface)),
        ),
        const SizedBox(height: 2),
        Text(unit, style: labelQuiet(theme.textTheme.labelLarge, color: muted)),
        const SizedBox(height: 10),
        Text(
          'last week $last',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
      ],
    );
  }
}

/// Records set in the last 30 days that still stand, grouped by workout day
/// and exercise.
class RecentRecords extends ConsumerWidget {
  const RecentRecords({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records = ref.watch(recentRecordsProvider).value;
    if (records == null) return const SizedBox.shrink();
    final now = ref.read(workoutClockProvider)();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = scheme.onSurfaceVariant;

    final groups = <(DateTime, String), List<String>>{};
    for (final (date, r) in records) {
      groups
          .putIfAbsent((date, r.exerciseName), () => [])
          .add('${r.title}: ${r.value}');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(context, 'Recent records'),
        const SizedBox(height: 8),
        Container(
          key: const Key('recent-records'),
          width: double.infinity,
          decoration: _panel(scheme),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: groups.isEmpty
              ? Text(
                  'No new records in the last 30 days. Beat a best weight or '
                  'rep count and it shows up here.',
                  key: const Key('recent-records-empty'),
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 14,
                  children: [
                    for (final MapEntry(key: (date, name), value: lines)
                        in groups.entries)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.emoji_events, color: scheme.primary),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(name, style: titleNarrow(18)),
                                for (final l in lines)
                                  Text(
                                    l,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: muted,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            recordDayLabel(date, now),
                            style: labelQuiet(
                              theme.textTheme.labelMedium,
                              color: muted,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
