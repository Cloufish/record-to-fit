import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/workout_session.dart';
import '../../platform/reminder_scheduler.dart';
import '../../platform/permissions.dart';
import '../../platform/workout_service.dart';
import 'active_workout_screen.dart';
import 'permission_checklist_screen.dart';
import 'rest_controller.dart';
import 'set_timer_controller.dart';
import 'workout_notice_sync.dart';
import 'workout_providers.dart';

Future<void> _openActive(BuildContext context) => Navigator.of(context)
    .push(MaterialPageRoute<void>(builder: (_) => const ActiveWorkoutScreen()));

bool _starting = false;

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
  // Shared guard: a second tap (from any tab) while a start is underway is
  // ignored, so only one workout row is ever created.
  if (_starting) return;
  _starting = true;
  bool started;
  try {
    started = await _prepareAndStart(context, ref, routineId);
  } finally {
    _starting = false;
  }
  if (!started || !context.mounted) return;
  await _openActive(context);
}

Future<bool> _prepareAndStart(
  BuildContext context,
  WidgetRef ref,
  int? routineId,
) async {
  final granted = allRequiredGranted(
    await ref.read(permissionCheckerProvider).checkAll(),
  );
  if (!context.mounted) return false;
  if (!granted) {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const PermissionChecklistScreen(),
      ),
    );
    if (ok != true || !context.mounted) return false;
  }
  // AppShell keeps this alive; reading it here too covers a start from
  // anywhere else, before the session exists.
  ref.read(workoutNoticeSyncProvider);
  final session = ref.read(workoutSessionProvider.notifier);
  if (routineId == null) {
    await session.startEmpty();
  } else {
    await session.startFromRoutine(routineId);
  }
  return true;
}

/// Rebuilds the session for an unfinished workout and opens it.
Future<void> resumeWorkout(
  BuildContext context,
  WidgetRef ref,
  int workoutId,
) async {
  ref.read(workoutNoticeSyncProvider);
  if (ref.read(workoutSessionProvider).workoutId != workoutId) {
    // Rest first, so the session's first notification already shows it.
    await ref.read(restControllerProvider.notifier).restore(workoutId);
    await ref.read(workoutSessionProvider.notifier).resume(workoutId);
  }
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
    requestReminderRebuildFromUi(ref);
  }
  // A leftover workout's service may still be running from a previous launch.
  await ref.read(workoutServiceProvider).stop();
  await ref.read(restControllerProvider.notifier).cancel();
  await ref.read(setTimerProvider.notifier).cancel();
}
