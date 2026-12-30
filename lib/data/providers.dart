import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'package:drift/drift.dart' show TableUpdateQuery;

import '../domain/appearance.dart';
import '../domain/heatmap.dart';
import '../domain/plan.dart';
import '../domain/popularity.dart';
import '../domain/routine_phase.dart';
import '../domain/streak.dart';
import 'achievement_service.dart';
import 'db.dart';
import 'estimate_service.dart';
import 'exercise_repo.dart';
import 'measurement_repo.dart';
import 'photo_repo.dart';
import 'plan_repo.dart';
import 'routine_repo.dart';
import 'settings_repo.dart';
import 'webhook_service.dart';
import 'workout_repo.dart';

/// Must be overridden in `main()` (and in tests).
final databaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError('databaseProvider must be overridden'),
);

/// App documents directory; must be overridden in `main()` (and in tests).
final appDocsDirProvider = Provider<Directory>(
  (ref) => throw UnimplementedError('appDocsDirProvider must be overridden'),
);

final exerciseRepoProvider = Provider<ExerciseRepo>(
  (ref) =>
      ExerciseRepo(ref.watch(databaseProvider), ref.watch(appDocsDirProvider)),
);

final routineRepoProvider = Provider<RoutineRepo>(
  (ref) => RoutineRepo(ref.watch(databaseProvider)),
);

final settingsRepoProvider = Provider<SettingsRepo>(
  (ref) => SettingsRepo(ref.watch(databaseProvider)),
);

/// Clock used by workout logging; overridden in tests for determinism.
final workoutClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

final workoutRepoProvider = Provider<WorkoutRepo>(
  (ref) => WorkoutRepo(
    ref.watch(databaseProvider),
    now: ref.watch(workoutClockProvider),
  ),
);

/// Posts finished workouts to the user's webhook (n8n and the like).
final webhookServiceProvider = Provider<WebhookService>(
  (ref) => WebhookService(
    ref.watch(workoutRepoProvider),
    ref.watch(settingsRepoProvider),
  ),
);

final measurementRepoProvider = Provider<MeasurementRepo>(
  (ref) => MeasurementRepo(ref.watch(databaseProvider)),
);

/// App cache directory (`getTemporaryDirectory()`); overridden in `main()`.
/// Camera captures land here and are deleted after being copied.
final photoCacheDirProvider = Provider<Directory>(
  (ref) => Directory.systemTemp,
);

final photoRepoProvider = Provider<PhotoRepo>(
  (ref) => PhotoRepo(
    ref.watch(databaseProvider),
    ref.watch(appDocsDirProvider),
    cacheDir: ref.watch(photoCacheDirProvider),
  ),
);

/// Runs after a successful backup import (the library has been re-seeded and
/// the DB replaced). Later features (e.g. the reminders scheduler) override
/// this to rebuild their state.
final afterImportProvider = Provider<Future<void> Function()>(
  (ref) => () async {},
);

final planRepoProvider = Provider<PlanRepo>(
  (ref) =>
      PlanRepo(ref.watch(databaseProvider), ref.watch(workoutClockProvider)),
);

/// Emits once, then again whenever the plan or any workout data changes.
Stream<void> _planOrWorkoutChanges(AppDatabase db) async* {
  yield null;
  await for (final _ in db.tableUpdates(
    TableUpdateQuery.onAllTables([
      db.planVersions,
      db.planVersionDays,
      db.dayOverrides,
      db.workouts,
      db.workoutSets,
    ]),
  )) {
    yield null;
  }
}

/// The streak as of today; refreshes after workouts and plan edits.
final streakProvider = StreamProvider.autoDispose<StreakResult>((ref) async* {
  final db = ref.watch(databaseProvider);
  final plan = ref.watch(planRepoProvider);
  final workouts = ref.watch(workoutRepoProvider);
  final now = ref.watch(workoutClockProvider);
  await for (final _ in _planOrWorkoutChanges(db)) {
    yield await loadStreak(plan, workouts, now());
  }
});

/// The year heatmap of working sets per day; refreshes after workouts.
final heatmapProvider = StreamProvider.autoDispose<Heatmap>((ref) async* {
  final db = ref.watch(databaseProvider);
  final workouts = ref.watch(workoutRepoProvider);
  final now = ref.watch(workoutClockProvider);
  await for (final _ in _planOrWorkoutChanges(db)) {
    final today = dayOf(now());
    // 53 weeks back from this Monday, with a margin; the builder trims.
    final from = addDays(today, -7 * 54);
    yield buildHeatmap(
      setsPerDay: await workouts.workingSetsPerDay(from, addDays(today, 1)),
      today: today,
      firstWorkout: await workouts.firstFinishedWorkoutAt(),
    );
  }
});

/// Plan and marks for the month whose first day is the family key.
final calendarMonthProvider = StreamProvider.autoDispose
    .family<MonthData, DateTime>((ref, month) async* {
      final db = ref.watch(databaseProvider);
      final plan = ref.watch(planRepoProvider);
      final workouts = ref.watch(workoutRepoProvider);
      final now = ref.watch(workoutClockProvider);
      await for (final _ in _planOrWorkoutChanges(db)) {
        yield await loadMonth(plan, workouts, month, now());
      }
    });

/// Curated popularity (id to 4 or 5 stars) bundled with the app.
final curatedPopularityProvider = FutureProvider<Map<String, int>>((ref) async {
  final raw = jsonDecode(
    await rootBundle.loadString('assets/exercises/popularity.json'),
  ) as Map<String, dynamic>;
  return {for (final e in raw.entries) e.key: e.value as int};
});

/// Bundled warm-up / cool-down tags (exercise id to phases).
final routinePhaseTagsProvider = FutureProvider<Map<String, Set<RoutinePhase>>>(
  (ref) async {
    final raw = jsonDecode(
      await rootBundle.loadString('assets/exercises/routine_phase.json'),
    ) as Map<String, dynamic>;
    return parseRoutinePhaseTags(raw);
  },
);

/// Personal usage over the last 90 days; refreshes when workouts change.
final usageCountsProvider = StreamProvider<Map<String, int>>((ref) {
  final since = ref
      .watch(workoutClockProvider)()
      .subtract(const Duration(days: 90));
  return ref.watch(workoutRepoProvider).watchUsageCounts(since: since);
});

final librarySortProvider = StreamProvider<LibrarySort>(
  (ref) => ref.watch(settingsRepoProvider).watchLibrarySort(),
);

final libraryViewProvider = StreamProvider<LibraryView>(
  (ref) => ref.watch(settingsRepoProvider).watchLibraryView(),
);

/// Ids of favourite exercises.
final favoritesProvider = StreamProvider<Set<String>>(
  (ref) => ref.watch(settingsRepoProvider).watchFavorites(),
);

/// Ids of exercises whose "How to" stays closed during a workout.
final hiddenHowToProvider = StreamProvider<Set<String>>(
  (ref) => ref.watch(settingsRepoProvider).watchHowToHidden(),
);

/// Palette index per routine id (see `domain/routine_colors.dart`).
final routineColorsProvider = StreamProvider<Map<int, int>>(
  (ref) => ref.watch(settingsRepoProvider).watchRoutineColors(),
);

/// Assumed seconds per rep-based set for routine duration estimates.
final setSecondsProvider = StreamProvider<int>(
  (ref) => ref.watch(settingsRepoProvider).watchSetSeconds(),
);

final estimateServiceProvider = Provider<EstimateService>(
  (ref) => EstimateService(ref.watch(databaseProvider)),
);

/// Stored actual/base duration ratios per routine id.
final estimateRatiosProvider = StreamProvider<Map<int, List<double>>>(
  (ref) => ref.watch(settingsRepoProvider).watchEstimateRatios(),
);

final workoutLockEnabledProvider = StreamProvider<bool>(
  (ref) => ref.watch(settingsRepoProvider).watchWorkoutLockEnabled(),
);

final restSoundProvider = StreamProvider<bool>(
  (ref) => ref.watch(settingsRepoProvider).watchRestSoundEnabled(),
);

/// Owner-set body weight shares per exercise id (0-1).
final bodyWeightSharesProvider = StreamProvider<Map<String, double>>(
  (ref) => ref.watch(settingsRepoProvider).watchShares(),
);

/// Body weight entries in kg, oldest first, one per day (latest of the day).
final bodyWeightHistoryProvider = StreamProvider<List<(DateTime, double)>>((
  ref,
) {
  final db = ref.watch(databaseProvider);
  final repo = ref.watch(measurementRepoProvider);
  return db
      .customSelect(
        'SELECT 1',
        readsFrom: {db.measurements, db.measurementTypes},
      )
      .watch()
      .asyncMap((_) async {
        final types = await db.select(db.measurementTypes).get();
        final id = types.where((t) => t.isBodyWeight).firstOrNull?.id;
        final series = await repo.valueSeries(id);
        return [...series]..sort((a, b) => a.$1.compareTo(b.$1));
      });
});

final trackRpeProvider = StreamProvider<bool>(
  (ref) => ref.watch(settingsRepoProvider).watchTrackRpe(),
);

final appearanceProvider = StreamProvider<Appearance>(
  (ref) => ref.watch(settingsRepoProvider).watchAppearance(),
);

final achievementServiceProvider = Provider<AchievementService>(
  (ref) => AchievementService(
    settings: ref.watch(settingsRepoProvider),
    workouts: ref.watch(workoutRepoProvider),
    measurements: ref.watch(measurementRepoProvider),
    plan: ref.watch(planRepoProvider),
    phaseTags: () => ref.read(routinePhaseTagsProvider.future),
    now: ref.watch(workoutClockProvider),
  ),
);

/// Emits at once, then after a quiet period of [_achievementDebounce] whenever
/// anything achievements are computed from changes (a workout writes many
/// rows in quick succession).
const _achievementDebounce = Duration(milliseconds: 500);

Stream<void> _achievementInputChanges(AppDatabase db) {
  late final StreamController<void> out;
  StreamSubscription<void>? sub;
  Timer? timer;
  out = StreamController<void>(
    onListen: () {
      out.add(null);
      sub = db
          .tableUpdates(
            TableUpdateQuery.onAllTables([
              db.planVersions,
              db.planVersionDays,
              db.dayOverrides,
              db.workouts,
              db.workoutSets,
              db.measurements,
              db.measurementTypes,
            ]),
          )
          .listen((_) {
            timer?.cancel();
            timer = Timer(_achievementDebounce, () => out.add(null));
          });
    },
    onCancel: () async {
      timer?.cancel();
      await sub?.cancel();
    },
  );
  return out.stream;
}

/// Every achievement with progress and earned date; backfills stored dates on
/// first use and refreshes when workouts, measurements or the plan change.
final achievementsProvider = StreamProvider.autoDispose<List<AchievementState>>(
  (ref) async* {
    final service = ref.watch(achievementServiceProvider);
    await service.backfillIfNeeded();
    await for (final _ in _achievementInputChanges(
      ref.watch(databaseProvider),
    )) {
      yield await service.load();
    }
  },
);

/// Earned count from the stored dates only; does not evaluate any history.
final earnedAchievementCountProvider = StreamProvider<int>(
  (ref) => ref.watch(settingsRepoProvider).watchEarnedAchievementCount(),
);
