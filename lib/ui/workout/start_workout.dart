import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/workout_session.dart';
import '../../platform/permissions.dart';
import '../../platform/workout_service.dart';
import 'active_workout_screen.dart';
import 'permission_checklist_screen.dart';
import 'rest_controller.dart';
import 'workout_providers.dart';

Future<void> _openActive(BuildContext context) => Navigator.of(context).push(
  MaterialPageRoute<void>(builder: (_) => const ActiveWorkoutScreen()),
);

/// Runs the permission check, starts the workout and opens the active screen.
/// With no [routineId] it starts an empty workout. If a workout is already in
/// progress it just reopens that one.
Future<void> startWorkout(
  BuildContext context,
  WidgetRef ref, {
  int? routineId,
}) async {
  if (ref.read(workoutSessionProvider).workoutId != null) {
    return _openActive(context);
  }
  final granted = allRequiredGranted(
    await ref.read(permissionCheckerProvider).checkAll(),
  );
  if (!context.mounted) return;
  if (!granted) {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const PermissionChecklistScreen(),
      ),
    );
    if (ok != true || !context.mounted) return;
  }
  final session = ref.read(workoutSessionProvider.notifier);
  if (routineId == null) {
    await session.startEmpty();
  } else {
    await session.startFromRoutine(routineId);
  }
  await ref.read(workoutServiceProvider).start('Workout in progress');
  if (!context.mounted) return;
  await _openActive(context);
}

/// Rebuilds the session for an unfinished workout and opens it.
Future<void> resumeWorkout(
  BuildContext context,
  WidgetRef ref,
  int workoutId,
) async {
  if (ref.read(workoutSessionProvider).workoutId != workoutId) {
    await ref.read(workoutSessionProvider.notifier).resume(workoutId);
  }
  await ref.read(workoutServiceProvider).start('Workout in progress');
  if (!context.mounted) return;
  await _openActive(context);
}

/// Discards an unfinished workout (live or left over from a previous launch),
/// silencing any rest alarm and the foreground service.
Future<void> discardUnfinished(WidgetRef ref, int workoutId) async {
  final session = ref.read(workoutSessionProvider.notifier);
  if (ref.read(workoutSessionProvider).workoutId == workoutId) {
    await session.discard();
  } else {
    await ref.read(workoutRepoProvider).discard(workoutId);
    ref.invalidate(unfinishedWorkoutProvider);
  }
  await ref.read(restControllerProvider.notifier).cancel();
  await ref.read(workoutServiceProvider).stop();
}
