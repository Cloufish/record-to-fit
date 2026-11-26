import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../domain/workout_session.dart';
import '../../platform/workout_service.dart';
import 'rest_controller.dart';

/// "Bench Press · set 3 of 4"; just the name for an ad-hoc exercise (no
/// planned set count) or one whose sets are all done.
String _setLabel(SessionExercise e, int setIndex) =>
    e.target == null || e.isFinished
    ? e.exercise.name
    : '${e.exercise.name} · set ${setIndex + 1} of ${e.plannedSets}';

/// What the notification should show now, or null with no workout running.
WorkoutNotice? noticeFor(
  WorkoutSessionState session,
  RestState rest,
  DateTime now,
) {
  final startedAt = session.startedAt;
  if (session.workoutId == null || startedAt == null) return null;
  final cur = session.current;
  final label = cur == null ? '' : _setLabel(cur, session.currentSetIndex);
  if (rest.pausedRemaining case final left?) {
    return RestPaused(remaining: left, nextLabel: label);
  }
  if (rest.isResting(now)) {
    return RestCountdown(endsAt: rest.endsAt!, nextLabel: label);
  }
  return WorkoutClock(startedAt: startedAt, label: label);
}

/// Pushes the notification on every rest/set/exercise change and stops it when
/// the workout ends. Create it once (read or watch); it then lives on.
///
/// Calls reach the platform one at a time and in order, so a late `show` can
/// never resurrect a notification after `stop`. Failures are swallowed: the
/// notification must never break logging.
final workoutNoticeSyncProvider = Provider<void>((ref) {
  final service = ref.read(workoutServiceProvider);
  NotificationContent? shown;
  var active = false;
  var queue = Future<void>.value();

  void enqueue(Future<void> Function() call) {
    queue = queue.then((_) => call()).catchError((_) {});
  }

  void sync() {
    final notice = noticeFor(
      ref.read(workoutSessionProvider),
      ref.read(restControllerProvider),
      ref.read(workoutClockProvider)(),
    );
    if (notice == null) {
      if (active) {
        active = false;
        shown = null;
        enqueue(service.stop);
      }
      return;
    }
    final content = contentFor(notice);
    if (active && content == shown) return;
    active = true;
    shown = content;
    enqueue(() => service.show(notice));
  }

  ref.listen(workoutSessionProvider, (_, _) => sync(), fireImmediately: true);
  ref.listen(restControllerProvider, (_, _) => sync());
});
