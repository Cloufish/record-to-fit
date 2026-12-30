import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../domain/workout_session.dart';
import '../../platform/workout_service.dart';
import 'rest_controller.dart';
import 'set_timer_controller.dart';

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
  DateTime now, {
  SetTimerState setTimer = const SetTimerState(),
}) {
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
  if (setTimer.pausedRemaining case final left?) {
    return SetPaused(remaining: left, label: label);
  }
  if (setTimer.endsAt case final end? when end.isAfter(now)) {
    return SetCountdown(endsAt: end, label: label);
  }
  return ReadyForSet(
    label: cur?.exercise.name ?? '',
    setText: cur == null || cur.target == null || cur.isFinished
        ? null
        : 'Set ${session.currentSetIndex + 1} of ${cur.plannedSets}',
  );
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
  var first = true;
  var queue = Future<void>.value();

  void enqueue(Future<void> Function() call, {void Function()? onError}) {
    queue = queue.then((_) => call()).catchError((_) => onError?.call());
  }

  void sync() {
    final notice = noticeFor(
      ref.read(workoutSessionProvider),
      ref.read(restControllerProvider),
      ref.read(workoutClockProvider)(),
      setTimer: ref.read(setTimerProvider),
    );
    if (notice == null) {
      // The first sync also stops: a service left over from a previous engine
      // (it survives swipe-away) would otherwise keep ticking.
      if (active || first) {
        active = false;
        shown = null;
        enqueue(service.stop);
      }
      first = false;
      return;
    }
    final content = contentFor(notice);
    if (active && content == shown) return;
    first = false;
    active = true;
    shown = content;
    // A failed show must not block re-sending the same content.
    enqueue(
      () => service.show(notice),
      onError: () {
        if (shown == content) shown = null;
      },
    );
  }

  ref.listen(workoutSessionProvider, (_, _) => sync(), fireImmediately: true);
  ref.listen(restControllerProvider, (_, _) => sync());
  ref.listen(setTimerProvider, (_, _) => sync());
});
