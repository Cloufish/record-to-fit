import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/plan_repo.dart';
import '../data/providers.dart';
import '../data/routine_repo.dart';
import '../data/settings_repo.dart';
import '../data/workout_repo.dart';
import '../domain/plan.dart';
import '../domain/reminder_facts.dart';
import '../domain/reminder_messages.dart';
import '../domain/reminder_schedule.dart';
import 'notifications.dart';

/// Days ahead that reminders are scheduled for (today included).
const reminderHorizonDays = 28;

/// Rebuilds the pending reminder notifications from the plan, the workouts and
/// the reminder settings. Only ids in `[reminderIdStart, reminderIdEnd)` are
/// ever touched, so the rest alarm is never cancelled.
class ReminderScheduler {
  ReminderScheduler(
    this._port, {
    required SettingsRepo settings,
    required PlanRepo plan,
    required WorkoutRepo workouts,
    required RoutineRepo routines,
    required DateTime Function() now,
    required Random rng,
  }) : _settings = settings,
       _plan = plan,
       _workouts = workouts,
       _routines = routines,
       _now = now,
       _rng = rng;

  final NotificationsPort _port;
  final SettingsRepo _settings;
  final PlanRepo _plan;
  final WorkoutRepo _workouts;
  final RoutineRepo _routines;
  final DateTime Function() _now;
  final Random _rng;

  Future<void> _tail = Future.value();

  /// Cancels every pending reminder and schedules a fresh set. Calls queue up,
  /// so overlapping rebuilds never interleave.
  Future<void> rebuild() {
    final run = _tail.then((_) => _rebuild());
    _tail = run.then<void>((_) {}, onError: (_) {});
    return run;
  }

  Future<void> _rebuild() async {
    // Keeps the stored zone current; the schedule below is computed from local
    // wall-clock times, so a changed zone simply yields fresh instants.
    try {
      final zone = await _port.localTimezone();
      if (zone != await _settings.storedTimezone()) {
        await _settings.setStoredTimezone(zone);
      }
    } catch (_) {
      // Not fatal: reminders still schedule against the current local time.
    }

    final settings = await _settings.reminderSettings();
    final planned = <(int, DateTime, ReminderMessage)>[];
    var exact = false;
    final recent = await _settings.recentTemplateIds();
    if (settings.enabled) {
      // Everything is computed before anything is cancelled, so a failure here
      // leaves the previous reminders in place.
      final now = _now();
      final today = dayOf(now);
      final days = await _plan.planBetween(
        today,
        addDays(today, reminderHorizonDays - 1),
      );
      final facts = await ReminderFactsLoader.load(
        plan: _plan,
        workouts: _workouts,
        routines: _routines,
        settings: _settings,
        now: now,
        horizonEnd: addDays(today, reminderHorizonDays - 1),
      );
      final schedule = buildSchedule(
        now: now,
        days: days,
        settings: settings,
        lastTrainedDate: facts.lastTrainedDate,
        workoutStartedToday: await _workoutToday(today),
      );
      exact = await _port.canScheduleExact();
      final factsByDate = <DateTime, ReminderFacts>{};
      for (var i = 0; i < schedule.length; i++) {
        final r = schedule[i];
        final f = factsByDate[r.forDate] ??= await facts.factsFor(r.forDate);
        final message = compose(r.slot, f, recentIds: recent, rng: _rng);
        recent.add(message.templateId);
        if (recent.length > 10) recent.removeAt(0);
        planned.add((reminderIdStart + i, r.at, message));
      }
    }

    for (final id in await _port.pendingIds()) {
      if (id >= reminderIdStart && id < reminderIdEnd) await _port.cancel(id);
    }
    for (final (id, at, message) in planned) {
      await _scheduleOne(id, at, message, exact);
    }
    if (settings.enabled) await _settings.setRecentTemplateIds(recent);
  }

  /// Whether a workout that should silence today's reminders exists: one in
  /// progress, or one with at least one working set. A stale finished row
  /// with nothing logged neither counts as trained nor silences reminders.
  Future<bool> _workoutToday(DateTime today) async {
    final todays = await _workouts.workoutsOn(today);
    if (todays.any((w) => w.finishedAt == null)) return true;
    return (await _workouts.trainedDayCounts(today, today)).isNotEmpty;
  }

  /// Schedules one reminder; if an exact alarm is refused (e.g. permission
  /// revoked meanwhile) it is retried inexact, and a second failure only
  /// loses that one reminder.
  Future<void> _scheduleOne(
    int id,
    DateTime at,
    ReminderMessage m,
    bool exact,
  ) async {
    for (final useExact in exact ? [true, false] : [false]) {
      try {
        await _port.schedule(
          id,
          at,
          m.title,
          m.body,
          channelId: reminderChannelId,
          exact: useExact,
          payload: openWorkoutPayload,
        );
        return;
      } catch (_) {
        // Try the next mode, then give up on this reminder only.
      }
    }
  }
}

final notificationsPortProvider = Provider<NotificationsPort>(
  (ref) => PluginNotificationsPort(),
);

final reminderSchedulerProvider = Provider<ReminderScheduler>(
  (ref) => ReminderScheduler(
    ref.watch(notificationsPortProvider),
    settings: ref.watch(settingsRepoProvider),
    plan: ref.watch(planRepoProvider),
    workouts: ref.watch(workoutRepoProvider),
    routines: ref.watch(routineRepoProvider),
    now: ref.watch(workoutClockProvider),
    rng: Random(),
  ),
);

/// Coalesces bursts of rebuild requests into one run, 500 ms after the last.
/// The pending timer is dropped when the provider scope is disposed.
class ReminderRebuildDebouncer {
  ReminderRebuildDebouncer(this._run);

  final Future<void> Function() _run;
  Timer? _timer;

  void request() {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 500), () async {
      try {
        await _run();
      } catch (_) {
        // Reminders are best effort and must never surface as app errors.
      }
    });
  }

  void dispose() => _timer?.cancel();
}

final reminderRebuildDebouncerProvider = Provider<ReminderRebuildDebouncer>((
  ref,
) {
  final d = ReminderRebuildDebouncer(
    () => ref.read(reminderSchedulerProvider).rebuild(),
  );
  ref.onDispose(d.dispose);
  return d;
});

/// Asks for the reminder schedule to be rebuilt soon. Safe to call from
/// anywhere: failures (e.g. no notification plugin in tests) are swallowed.
void requestReminderRebuild(Ref ref) =>
    ref.read(reminderRebuildDebouncerProvider).request();

/// Same as [requestReminderRebuild] for widget code.
void requestReminderRebuildFromUi(WidgetRef ref) =>
    ref.read(reminderRebuildDebouncerProvider).request();
