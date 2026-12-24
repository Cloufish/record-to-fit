import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/routine_repo.dart' show expandedExerciseCount;
import '../routines/routines_screen.dart';
import '../common/labels.dart';
import 'calendar_section.dart';
import 'history_screen.dart';
import 'recovery_card.dart';
import 'start_workout.dart';
import 'workout_providers.dart';
import '../common/insets.dart';

class WorkoutTab extends ConsumerWidget {
  const WorkoutTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unfinished = ref.watch(unfinishedWorkoutProvider).value;
    final routines = ref.watch(routinesProvider).value ?? const [];
    return Scaffold(
      appBar: AppBar(title: const Text('Workout')),
      body: ListView(
        padding: withBottomInset(context, const EdgeInsets.only(bottom: 24)),
        children: [
          const CalendarSection(),
          if (unfinished != null)
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: ListTile(
                key: const Key('resume-card'),
                leading: const Icon(Icons.play_circle),
                title: const Text('Resume workout'),
                subtitle: Text(
                  '${unfinished.routineName ?? 'Workout'} · started '
                  '${formatDateTime(unfinished.startedAt)}',
                ),
                onTap: () => resumeWorkout(context, ref, unfinished.id),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: FilledButton.icon(
              key: const Key('start-empty'),
              onPressed: () => startWorkout(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('Start empty workout'),
            ),
          ),
          const RecoveryCard(),
          if (routines.isNotEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text('Routines'),
            ),
          for (final r in routines)
            ListTile(
              title: Text(r.routine.name),
              subtitle: Text('${expandedExerciseCount(r)} exercises'),
              trailing: FilledButton.tonal(
                onPressed: () =>
                    startWorkout(context, ref, routineId: r.routine.id),
                child: const Text('Start'),
              ),
            ),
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
