import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/auto_move.dart';
import '../domain/plan.dart';
import '../platform/reminder_scheduler.dart';
import 'db.dart';
import 'plan_repo.dart';
import 'providers.dart';
import 'settings_repo.dart';
import 'workout_repo.dart';

/// Moves recently missed planned days to the next free day, once per app day.
class AutoMoveService {
  AutoMoveService({
    required AppDatabase db,
    required SettingsRepo settings,
    required PlanRepo plan,
    required WorkoutRepo workouts,
    required DateTime Function() now,
    required void Function() onMoved,
  }) : _db = db,
       _settings = settings,
       _plan = plan,
       _workouts = workouts,
       _now = now,
       _onMoved = onMoved;

  final AppDatabase _db;
  final SettingsRepo _settings;
  final PlanRepo _plan;
  final WorkoutRepo _workouts;
  final DateTime Function() _now;
  final void Function() _onMoved;

  Future<void> _tail = Future.value();

  /// Runs the reconcile unless disabled or already done today. Returns the
  /// moves made (empty when none). Concurrent calls run one after another.
  Future<List<AutoMove>> runIfDue() {
    final result = _tail.then((_) => _run());
    _tail = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<List<AutoMove>> _run() async {
    if (!await _settings.autoMoveEnabled()) return const [];
    final today = dayOf(_now());
    if (await _settings.autoMoveLastRun() == today) return const [];
    var since = await _settings.autoMoveSince();
    if (since == null) {
      since = today;
      await _settings.setAutoMoveSince(today);
    }
    final moves = await _reconcile(today, since);
    await _settings.setAutoMoveLastRun(today);
    if (moves.isNotEmpty) _onMoved();
    return moves;
  }

  Future<List<AutoMove>> _reconcile(DateTime today, DateTime since) async {
    final first = await _plan.firstEffectiveDate();
    final windowStart = addDays(today, -7);
    final from = since.isAfter(windowStart) ? since : windowStart;
    if (first == null || !from.isBefore(today)) return const [];
    final start = first.isAfter(from) ? first : from;
    final ids = {for (final r in await _db.select(_db.routines).get()) r.id};
    await _settings.pruneRoutineAutoMove(ids);
    final days = [
      for (final d in await _plan.planBetween(start, addDays(today, 60)))
        // A deleted routine's day has nothing to move.
        if (d.routineId != null && !ids.contains(d.routineId))
          DayPlan(
            date: d.date,
            planned: d.planned,
            skipped: d.skipped,
            neutral: d.neutral,
            moved: d.moved,
          )
        else
          d,
    ];
    final moves = planAutoMoves(
      days: days,
      trainedCounts: await _workouts.trainedDayCounts(start, today),
      today: today,
      since: since,
      autoTargets: await _plan.autoTargets(),
      excludedRoutines: await _settings.autoMoveExcludedRoutines(),
    );
    // One move failing (the plan changed meanwhile) must not block the rest.
    final applied = <AutoMove>[];
    for (final m in moves) {
      try {
        await _plan.autoMove(m.from, m.to);
        applied.add(m);
      } on Object {
        continue;
      }
    }
    return applied;
  }
}

final autoMoveServiceProvider = Provider<AutoMoveService>(
  (ref) => AutoMoveService(
    db: ref.watch(databaseProvider),
    settings: ref.watch(settingsRepoProvider),
    plan: ref.watch(planRepoProvider),
    workouts: ref.watch(workoutRepoProvider),
    now: ref.watch(workoutClockProvider),
    onMoved: () => requestReminderRebuild(ref),
  ),
);

final autoMoveEnabledProvider = StreamProvider<bool>(
  (ref) => ref.watch(settingsRepoProvider).watchAutoMoveEnabled(),
);

/// Ids of routines switched off for auto-move.
final autoMoveExcludedProvider = StreamProvider<Set<int>>(
  (ref) => ref.watch(settingsRepoProvider).watchAutoMoveExcluded(),
);
