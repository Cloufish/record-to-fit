import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/routine_repo.dart' show expandedExerciseCount;
import '../../domain/muscles.dart';
import '../../domain/plan.dart';
import '../../domain/recovery.dart';
import '../../domain/streak.dart';
import '../common/labels.dart';
import '../routines/routines_screen.dart';
import '../type.dart';
import 'recovery_card.dart';
import 'start_workout.dart';

/// Today's planned routine, when the plan has one still to do; null when
/// nothing is planned, it is already trained, or the data is loading.
/// The routine id is null for a planned day without a routine.
final todayPlanProvider = Provider.autoDispose<(int?,)?>((ref) {
  final today = dayOf(ref.watch(workoutClockProvider)());
  final data = ref
      .watch(calendarMonthProvider(DateTime(today.year, today.month)))
      .value;
  if (data == null || data.marks[today] != DayMark.pending) return null;
  for (final d in data.days) {
    if (d.date == today && d.planned && !d.skipped) return (d.routineId,);
  }
  return null;
});

/// The top of the Workout tab on a planned day: today's routine and one
/// large Start button.
class TodayCard extends ConsumerWidget {
  const TodayCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(todayPlanProvider);
    if (plan == null) return const SizedBox.shrink();
    final routines = ref.watch(routinesProvider).value ?? const [];
    final routine = [
      for (final r in routines)
        if (r.routine.id == plan.$1) r,
    ].firstOrNull;
    final recovery = ref.watch(recoveryProvider).value;
    final resting = routine == null || recovery == null
        ? const <MuscleGroup>[]
        : restingGroupsHit([
            for (final (_, e) in routine.items) e,
            for (final (_, b) in routine.blocks)
              for (final (_, e) in b.items) e,
          ], recovery);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: DecoratedBox(
        key: const Key('today-card'),
        decoration: BoxDecoration(
          color: scheme.primaryContainer,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Today',
                style: labelQuiet(
                  theme.textTheme.labelLarge,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                routine?.routine.name ?? 'Workout',
                key: const Key('today-routine'),
                style: titleNarrow(30, color: scheme.onPrimaryContainer),
              ),
              if (routine != null)
                Text(
                  exerciseCountLabel(expandedExerciseCount(routine)),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              if (resting.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  key: const Key('today-resting'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.bedtime_outlined,
                      size: 18,
                      color: scheme.onPrimaryContainer,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${_join([for (final g in resting) g.label])} '
                        '${resting.length == 1 ? 'still needs' : 'still need'} '
                        'rest from your last workout.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              FilledButton(
                key: const Key('today-start'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  textStyle: vary(
                    theme.textTheme.titleMedium,
                    weight: 700,
                    width: 108,
                  ),
                ),
                onPressed: () =>
                    startWorkout(context, ref, routineId: routine?.routine.id),
                child: const Text('Start'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Chest", "Chest and Triceps", "Chest, Back and Triceps".
String _join(List<String> parts) => parts.length <= 1
    ? parts.join()
    : '${parts.sublist(0, parts.length - 1).join(', ')} and ${parts.last}';
