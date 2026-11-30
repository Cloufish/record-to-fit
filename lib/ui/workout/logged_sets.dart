import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db.dart';
import '../../data/providers.dart';
import '../../domain/prefill.dart';
import '../../domain/units.dart';
import '../../domain/workout_session.dart';
import 'set_entry.dart';
import 'workout_detail_screen.dart' show describeSet;

/// The sets logged so far in this workout: the current exercise's open under
/// the entry, the others collapsed. Tap a set to edit or delete it; this works
/// during rest too.
class LoggedSets extends ConsumerWidget {
  const LoggedSets({super.key, required this.unit});

  final WeightUnit unit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(workoutSessionProvider);
    final cur = session.current;
    final others = [
      for (final e in session.exercises)
        if (e.order != cur?.order && e.done.isNotEmpty) e,
    ];
    if ((cur?.done.isEmpty ?? true) && others.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (cur != null && cur.done.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Sets done', style: Theme.of(context).textTheme.titleMedium),
          _rows(context, ref, cur),
        ],
        for (final e in others)
          ExpansionTile(
            key: Key('done-sets-${e.order}'),
            tilePadding: EdgeInsets.zero,
            title: Text('${e.exercise.name} (${e.done.length})'),
            children: [_rows(context, ref, e)],
          ),
      ],
    );
  }

  Widget _rows(BuildContext context, WidgetRef ref, SessionExercise e) {
    var working = 0;
    return Column(
      children: [
        for (final s in e.done)
          ListTile(
            key: Key('done-set-${s.id}'),
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Text(s.isWarmup ? 'Warm-up' : 'Set ${++working}'),
            title: Text(describeSet(s, unit)),
            trailing: const Icon(Icons.edit_outlined, size: 18),
            onTap: () => _edit(context, ref, e, s),
          ),
      ],
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    SessionExercise e,
    WorkoutSet s,
  ) async {
    final session = ref.read(workoutSessionProvider.notifier);
    final result = await showDialog<_EditResult>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(e.exercise.name),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SetEntry(
                type: s.setType,
                initial: SetValues(
                  weightKg: s.weightKg,
                  reps: s.reps,
                  seconds: s.seconds,
                  rpe: s.rpe,
                ),
                unit: unit,
                initialWarmup: s.isWarmup,
                trackRpe: ref.read(trackRpeProvider).value ?? true,
                doneLabel: 'Save',
                onDone: (v, {warmup = false}) =>
                    Navigator.of(ctx).pop(_EditResult(v, warmup)),
              ),
              TextButton.icon(
                key: const Key('delete-logged-set'),
                onPressed: () => Navigator.of(ctx).pop(_EditResult.delete),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Delete set'),
              ),
            ],
          ),
        ),
      ),
    );
    if (result == null || !context.mounted) return;
    if (result.values != null) {
      await session.updateLoggedSet(s, result.values!, warmup: result.warmup);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete set?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('confirm-delete-set'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) await session.deleteLoggedSet(s);
  }
}

class _EditResult {
  const _EditResult(this.values, this.warmup);
  const _EditResult._delete() : values = null, warmup = false;

  static const delete = _EditResult._delete();

  /// Null means delete.
  final SetValues? values;
  final bool warmup;
}
