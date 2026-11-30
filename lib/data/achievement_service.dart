import '../domain/achievements.dart';
import '../domain/plan.dart';
import '../domain/routine_phase.dart';
import 'measurement_repo.dart';
import 'plan_repo.dart';
import 'settings_repo.dart';
import 'workout_repo.dart';

/// An achievement with its current progress and (stored or computed) date.
class AchievementState {
  const AchievementState(this.def, this.result, this.earnedOn);

  final AchievementDef def;
  final AchievementResult result;

  /// The stored date when there is one, else the computed one.
  final DateTime? earnedOn;

  bool get earned => earnedOn != null;
  double get progress => earned ? 1 : result.progress;
  String get label => result.label;

  /// Body-weight-relative and not earned while no body weight is logged.
  bool get hidden => result.hidden && !earned;
}

/// Evaluates achievements from the stored history and persists earned dates
/// (settings `achievement.<id>`). An earned date is never removed or changed.
class AchievementService {
  AchievementService({
    required this.settings,
    required this.workouts,
    required this.measurements,
    required this.plan,
    required this.phaseTags,
    required this.now,
  });

  final SettingsRepo settings;
  final WorkoutRepo workouts;
  final MeasurementRepo measurements;
  final PlanRepo plan;
  final Future<Map<String, Set<RoutinePhase>>> Function() phaseTags;
  final DateTime Function() now;

  Future<void> _lock = Future.value();

  /// Runs [body] after every earlier call has finished, so overlapping
  /// backfills and checks cannot both announce the same achievement.
  Future<T> _serialized<T>(Future<T> Function() body) {
    final run = _lock.then((_) => body());
    _lock = run.then<void>((_) {}, onError: (_) {});
    return run;
  }

  Future<AchievementHistory> _history() async {
    final today = dayOf(now());
    final from = DateTime(1970);
    final to = DateTime(2200);
    final done = await workouts.finishedWorkoutsBetween(from, to);
    final sets = await workouts.allSetsWithExercises();

    final types = await measurements.watchAllTypes().first;
    final bodyType = types.where((t) => t.isBodyWeight).firstOrNull;
    final bodyWeights = await measurements.valueSeries(bodyType?.id);

    var series = const <(DateTime, int)>[];
    final first = await plan.firstEffectiveDate();
    if (first != null && !first.isAfter(today)) {
      series = streakSeries(
        days: await plan.planBetween(first, today),
        trainedCounts: await workouts.trainedDayCounts(first, today),
      );
    }
    return AchievementHistory(
      workouts: done,
      sets: sets,
      bodyWeights: bodyWeights,
      shares: await settings.shares(),
      streakSeries: series,
      phaseTags: await phaseTags(),
    );
  }

  /// Every catalogue entry with progress; stored dates win over computed
  /// ones. Writes nothing.
  Future<List<AchievementState>> load() async {
    final results = evaluate(await _history());
    final stored = await settings.achievementDates();
    return [
      for (final d in achievementCatalogue)
        AchievementState(
          d,
          results[d.id]!,
          stored[d.id] ?? results[d.id]!.earnedOn,
        ),
    ];
  }

  /// Stores the dates of everything already earned in the history without
  /// reporting it, once. Safe to call repeatedly.
  Future<void> backfillIfNeeded() => _serialized(() async {
    if (await settings.achievementsBackfilled()) return;
    await _store(silentBefore: null);
    await settings.setAchievementsBackfilled();
  });

  /// Stores newly earned achievements and returns their ids in catalogue
  /// order. Call after a workout is finished. Before the first backfill only
  /// achievements earned today are reported; older ones are stored silently.
  Future<List<String>> checkAfterWorkout() => _serialized(() async {
    final backfilled = await settings.achievementsBackfilled();
    final fresh = await _store(silentBefore: backfilled ? null : dayOf(now()));
    if (!backfilled) await settings.setAchievementsBackfilled();
    return fresh;
  });

  /// Persists computed dates that are not stored yet; returns the ids to
  /// announce (those whose date is not before [silentBefore]).
  Future<List<String>> _store({required DateTime? silentBefore}) async {
    final results = evaluate(await _history());
    final stored = await settings.achievementDates();
    final added = <String, DateTime>{};
    final announce = <String>[];
    for (final d in achievementCatalogue) {
      final on = results[d.id]!.earnedOn;
      if (on == null || stored.containsKey(d.id)) continue;
      added[d.id] = on;
      if (silentBefore == null || !on.isBefore(silentBefore)) {
        announce.add(d.id);
      }
    }
    if (added.isNotEmpty) await settings.setAchievementDates(added);
    return announce;
  }
}
