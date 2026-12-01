import 'package:drift/drift.dart';

import '../domain/routine_estimate.dart';
import '../domain/routine_expansion.dart';
import '../domain/set_type.dart';
import 'db.dart';
import 'routine_repo.dart';
import 'settings_repo.dart';

/// The routine's base estimate in seconds (see [estimateRoutineSeconds]), or
/// null for a routine without exercises.
int? routineBaseSeconds(RoutineWithItems data, int setSeconds) =>
    expandedBaseSeconds(expandRoutine(data), setSeconds);

/// The base estimate of an already expanded exercise list.
int? expandedBaseSeconds(List<ExpandedItem> items, int setSeconds) =>
    estimateRoutineSeconds([
      for (final item in items)
        EstimateItem(
          sets: item.targetSets,
          timedSeconds: item.setType == SetType.timed
              ? (item.targetSeconds ?? 30)
              : null,
          restSeconds: item.restSeconds,
        ),
    ], setSeconds: setSeconds);

/// Keeps the per-routine duration ratios behind the learned estimate.
///
/// Every read-modify-write runs in one transaction so a workout finishing
/// while the backfill runs cannot lose a ratio.
class EstimateService {
  EstimateService(this._db);

  final AppDatabase _db;

  Future<String?> _get(String key) async => (await (_db.select(
    _db.settings,
  )..where((s) => s.key.equals(key))).getSingleOrNull())?.value;

  Future<void> _put(String key, String value) => _db
      .into(_db.settings)
      .insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));

  Future<void> _delete(String key) =>
      (_db.delete(_db.settings)..where((s) => s.key.equals(key))).go();

  /// Remembers the routine's base estimate as it was when [workoutId] began.
  Future<void> storeSnapshot(int workoutId, int baseSeconds) =>
      _put(SettingsRepo.estimateSnapKey(workoutId), '$baseSeconds');

  /// Drops the snapshot of a workout that will never finish.
  Future<void> discardSnapshot(int workoutId) =>
      _delete(SettingsRepo.estimateSnapKey(workoutId));

  /// Turns a finished workout and its snapshot into a stored ratio, then
  /// deletes the snapshot. Call after the workout is marked finished.
  Future<void> recordFinish(int workoutId) => _db.transaction(() async {
    final snapKey = SettingsRepo.estimateSnapKey(workoutId);
    final base = int.tryParse(await _get(snapKey) ?? '');
    if (base == null) return;
    await _delete(snapKey);
    final w = await (_db.select(
      _db.workouts,
    )..where((w) => w.id.equals(workoutId))).getSingleOrNull();
    final routineId = w?.routineId;
    final finished = w?.finishedAt;
    if (w == null || routineId == null || finished == null || base <= 0) return;
    final actual = finished.difference(w.startedAt).inSeconds;
    final key = SettingsRepo.estimateRatioKey(routineId);
    final list = SettingsRepo.parseRatios(await _get(key));
    final next = pushRatio(list, actual / base);
    if (next.length != list.length || !_same(next, list)) {
      await _put(key, SettingsRepo.encodeRatios(next));
    }
  });

  static bool _same(List<double> a, List<double> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// One-time: seeds each routine's ratios from its last 5 finished workouts,
  /// taking the routine's current lines as the base. Safe to run again and
  /// alongside a workout finishing: ratios a finish stored first are kept as
  /// the newest entries, the seeds fill in behind them.
  Future<void> backfillIfNeeded() => _db.transaction(() async {
    if (await _get(SettingsRepo.estimateBackfilledKey) == 'true') return;
    final repo = RoutineRepo(_db);
    final seconds = await SettingsRepo(_db).setSeconds();
    for (final routine in await _routines(repo)) {
      final base = routineBaseSeconds(routine, seconds);
      if (base == null || base <= 0) continue;
      final id = routine.routine.id;
      final finished =
          await (_db.select(_db.workouts)
                ..where(
                  (w) => w.routineId.equals(id) & w.finishedAt.isNotNull(),
                )
                ..orderBy([(w) => OrderingTerm.desc(w.startedAt)])
                ..limit(maxRatios))
              .get();
      var seeds = <double>[];
      for (final w in finished.reversed) {
        seeds = pushRatio(
          seeds,
          w.finishedAt!.difference(w.startedAt).inSeconds / base,
        );
      }
      final key = SettingsRepo.estimateRatioKey(id);
      final existing = SettingsRepo.parseRatios(await _get(key));
      final older = seeds.length > existing.length
          ? seeds.sublist(0, seeds.length - existing.length)
          : <double>[];
      var merged = <double>[];
      for (final r in [...older, ...existing]) {
        merged = pushRatio(merged, r);
      }
      if (merged.isNotEmpty) {
        await _put(key, SettingsRepo.encodeRatios(merged));
      }
    }
    await _put(SettingsRepo.estimateBackfilledKey, 'true');
  });

  Future<List<RoutineWithItems>> _routines(RoutineRepo repo) async {
    final rows = await _db.select(_db.routines).get();
    return [for (final r in rows) await repo.get(r.id)];
  }
}
