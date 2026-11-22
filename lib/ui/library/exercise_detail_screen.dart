import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db.dart';
import '../../data/providers.dart';
import '../../domain/set_type.dart';
import '../common/exercise_image.dart';
import '../common/labels.dart';

final exerciseProvider = FutureProvider.autoDispose.family<Exercise, String>(
  (ref, id) => ref.watch(exerciseRepoProvider).get(id),
);

class ExerciseDetailScreen extends ConsumerWidget {
  const ExerciseDetailScreen({required this.exerciseId, super.key});

  final String exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(exerciseProvider(exerciseId));
    return Scaffold(
      appBar: AppBar(
        title: Text(async.value?.name ?? 'Exercise'),
        actions: [
          if (async.value?.isCustom ?? false)
            IconButton(
              tooltip: 'Delete exercise',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _confirmDelete(context, ref),
            ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (e) => _Body(exercise: e),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete exercise?'),
        content: const Text(
          'If it appears in past workouts or routines it is hidden instead, '
          'so your history is kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(exerciseRepoProvider).deleteCustom(exerciseId);
    if (context.mounted) Navigator.of(context).pop();
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.exercise});

  final Exercise exercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (exercise.images.isNotEmpty)
          SizedBox(
            height: 220,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final img in exercise.images)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: ExerciseImage(img, height: 220, fit: BoxFit.contain),
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 16),
        _kv(theme, 'Primary', exercise.primaryMuscles.map(capitalize).join(', ')),
        if (exercise.secondaryMuscles.isNotEmpty)
          _kv(theme, 'Secondary',
              exercise.secondaryMuscles.map(capitalize).join(', ')),
        _kv(theme, 'Equipment', capitalize(exercise.equipment ?? 'other')),
        _kv(theme, 'Category', capitalize(exercise.category)),
        const SizedBox(height: 8),
        DropdownButtonFormField<SetType>(
          initialValue: exercise.setType,
          decoration: const InputDecoration(
            labelText: 'Set type',
            border: OutlineInputBorder(),
          ),
          items: [
            for (final t in SetType.values)
              DropdownMenuItem(value: t, child: Text(setTypeLabel(t))),
          ],
          onChanged: (t) async {
            if (t == null) return;
            await ref.read(exerciseRepoProvider).setSetType(exercise.id, t);
            ref.invalidate(exerciseProvider(exercise.id));
          },
        ),
        const SizedBox(height: 16),
        // TODO(Task 11): replace this placeholder with the progress chart.
        Card(
          child: SizedBox(
            height: 120,
            child: Center(
              child: Text(
                'Progress chart (coming in a later update)',
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ),
        ),
        if (exercise.instructions.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Instructions', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final (i, step) in exercise.instructions.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('${i + 1}. $step'),
            ),
        ],
      ],
    );
  }

  Widget _kv(ThemeData theme, String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Text.rich(TextSpan(children: [
          TextSpan(text: '$k: ', style: theme.textTheme.labelLarge),
          TextSpan(text: v),
        ])),
      );
}
