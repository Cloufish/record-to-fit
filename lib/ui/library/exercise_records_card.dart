import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/best_set.dart';
import '../../domain/exercise_records.dart';
import '../../domain/set_type.dart';
import '../../domain/units.dart';
import '../common/panel.dart';
import '../type.dart';
import '../workout/workout_providers.dart';
import '../workout/workout_detail_screen.dart';
import 'exercise_progress_chart.dart' show exerciseSessionsProvider;
import 'exercise_set_type_view.dart';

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

/// "5 Mar 2026".
String _fullDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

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
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        Text('Records', style: vary(theme.textTheme.titleMedium, weight: 680)),
        const SizedBox(height: 8),
        Panel(
          child: Column(
            children: [
              for (final (i, r) in records.indexed) ...[
                if (i > 0) Divider(height: 1, color: scheme.outlineVariant),
                ListTile(
                  key: ValueKey('record-${r.title}'),
                  title: Text(r.title),
                  subtitle: Text(
                    r.detail == null
                        ? _fullDate(r.date)
                        : '${r.detail}, ${_fullDate(r.date)}',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                  trailing: Text(
                    r.value,
                    style: vary(
                      theme.textTheme.bodyLarge?.copyWith(
                        color: scheme.onSurface,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      weight: 720,
                    ),
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          WorkoutDetailScreen(workoutId: r.workoutId),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
