import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/best_set.dart';
import '../../domain/exercise_records.dart';
import '../../domain/set_type.dart';
import '../../domain/units.dart';
import '../workout/workout_providers.dart';
import '../workout/workout_detail_screen.dart';
import 'exercise_progress_chart.dart' show exerciseSessionsProvider;
import 'exercise_set_type_view.dart';

String _fullDate(DateTime d) => '${d.day}/${d.month}/${d.year}';

/// All-time records for an exercise; tapping one opens the workout it was
/// set in. Hidden until there is at least one record.
class ExerciseRecordsCard extends ConsumerWidget {
  const ExerciseRecordsCard({
    required this.exerciseId,
    required this.setType,
    super.key,
  });

  final String exerciseId;
  final SetType setType;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unit = ref.watch(weightUnitProvider).value ?? WeightUnit.kg;
    final sessions = ref.watch(exerciseSessionsProvider(exerciseId)).value;
    if (sessions == null) return const SizedBox.shrink();
    final choice = ref.watch(exerciseSetTypeChoiceProvider)[exerciseId];
    final records = exerciseRecords(
      viewSetType(setType, sessions, choice),
      sessions,
      unit: unit,
      load: ref.watch(exerciseLoadProvider(exerciseId)),
    );
    if (records.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Text('Records', style: theme.textTheme.titleMedium),
            ),
            for (final r in records)
              ListTile(
                key: ValueKey('record-${r.title}'),
                title: Text(r.title),
                subtitle: Text(
                  [
                    if (r.detail != null) r.detail!,
                    _fullDate(r.date),
                  ].join(' · '),
                ),
                trailing: Text(
                  r.value,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => WorkoutDetailScreen(workoutId: r.workoutId),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
