import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/routine_repo.dart' show expandedExerciseCount;
import '../../domain/routine_colors.dart';
import '../common/insets.dart';
import '../common/labels.dart';
import '../routines/color_swatch_row.dart';
import '../routines/routines_screen.dart';
import '../type.dart';
import 'calendar_section.dart';
import 'history_screen.dart';
import 'recovery_card.dart';
import 'start_workout.dart';
import 'today_card.dart';
import 'workout_providers.dart';

class WorkoutTab extends ConsumerWidget {
  const WorkoutTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unfinished = ref.watch(unfinishedWorkoutProvider).value;
    final routines = ref.watch(routinesProvider).value ?? const [];
    final colors = ref.watch(routineColorsProvider).value ?? const {};
    final planned = unfinished == null && ref.watch(todayPlanProvider) != null;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = scheme.onSurfaceVariant;
    return Scaffold(
      appBar: AppBar(title: const Text('Workout')),
      body: ListView(
        padding: withBottomInset(context, const EdgeInsets.only(bottom: 24)),
        children: [
          if (unfinished != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
              child: Material(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(22),
                child: ListTile(
                  key: const Key('resume-card'),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                  ),
                  textColor: scheme.onPrimaryContainer,
                  iconColor: scheme.onPrimaryContainer,
                  leading: const Icon(Icons.play_circle, size: 36),
                  title: Text(
                    'Resume workout',
                    style: titleNarrow(22, color: scheme.onPrimaryContainer),
                  ),
                  subtitle: Text(
                    '${unfinished.routineName ?? 'Workout'}, started '
                    '${formatDateTime(unfinished.startedAt)}',
                  ),
                  onTap: () => resumeWorkout(context, ref, unfinished.id),
                ),
              ),
            )
          else
            const TodayCard(),
          const CalendarSection(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: planned
                ? OutlinedButton.icon(
                    key: const Key('start-empty'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: () => startWorkout(context, ref),
                    icon: const Icon(Icons.add),
                    label: const Text('Start empty workout'),
                  )
                : FilledButton.icon(
                    key: const Key('start-empty'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: () => startWorkout(context, ref),
                    icon: const Icon(Icons.add),
                    label: const Text('Start empty workout'),
                  ),
          ),
          const RecoveryCard(),
          if (routines.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 4),
              child: Text(
                'Routines',
                style: vary(theme.textTheme.titleMedium, weight: 680),
              ),
            ),
          for (final r in routines)
            ListTile(
              contentPadding: const EdgeInsets.fromLTRB(16, 2, 12, 2),
              leading: colors[r.routine.id] == null
                  ? null
                  : RoutineColorDot(
                      color: routineColorAt(colors[r.routine.id]!),
                      size: 12,
                    ),
              minLeadingWidth: 12,
              horizontalTitleGap: 12,
              title: Text(r.routine.name, style: titleNarrow(20)),
              subtitle: Text(
                exerciseCountLabel(expandedExerciseCount(r)),
                style: theme.textTheme.bodyMedium?.copyWith(color: muted),
              ),
              trailing: FilledButton.tonal(
                onPressed: () =>
                    startWorkout(context, ref, routineId: r.routine.id),
                child: const Text('Start'),
              ),
            ),
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(Icons.history),
            title: const Text('History'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const HistoryScreen()),
            ),
          ),
        ],
      ),
    );
  }
}
