import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db.dart';
import '../../data/providers.dart';
import '../../data/routine_repo.dart' show expandedExerciseCount;
import '../routines/routine_editor_screen.dart';
import '../routines/routine_name_dialog.dart';

/// Asks whether to add an exercise that is already in the routine.
Future<bool> confirmAddAgain(
  BuildContext context,
  String exerciseName,
  String routineName,
) async {
  final again = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Already in routine'),
      content: Text('$exerciseName is already in $routineName. Add again?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Add again'),
        ),
      ],
    ),
  );
  return again == true;
}

/// Lets the user pick (or create) a routine and appends [exercise] to it.
Future<void> showAddToRoutineSheet(
  BuildContext context,
  WidgetRef ref,
  Exercise exercise,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  final repo = ref.read(routineRepoProvider);
  final routines = await repo.watchAll().first;
  if (!context.mounted) return;

  // Either an existing routine id, or -1 for "new routine".
  final picked = await showModalBottomSheet<int>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          for (final r in routines)
            ListTile(
              title: Text(r.routine.name),
              subtitle: Text(
                '${expandedExerciseCount(r)} ${expandedExerciseCount(r) == 1 ? 'exercise' : 'exercises'}',
              ),
              onTap: () => Navigator.pop(ctx, r.routine.id),
            ),
          ListTile(
            leading: const Icon(Icons.add),
            title: const Text('+ New routine'),
            onTap: () => Navigator.pop(ctx, -1),
          ),
        ],
      ),
    ),
  );
  if (picked == null || !context.mounted) return;

  late final int routineId;
  late final String routineName;
  if (picked == -1) {
    final name = await showRoutineNameDialog(context);
    if (name == null) return;
    routineId = await repo.create(name);
    routineName = name;
  } else {
    routineId = picked;
    routineName = routines
        .firstWhere((r) => r.routine.id == picked)
        .routine
        .name;
    if (await repo.containsExercise(routineId, exercise.id)) {
      if (!context.mounted) return;
      if (!await confirmAddAgain(context, exercise.name, routineName)) return;
    }
  }

  await repo.addExercise(routineId, exercise.id);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('Added to $routineName'),
        action: SnackBarAction(
          label: 'Edit',
          onPressed: () => navigator.push(
            MaterialPageRoute<void>(
              builder: (_) => RoutineEditorScreen(routineId: routineId),
            ),
          ),
        ),
      ),
    );
}
