import 'package:drift/drift.dart';

import '../domain/routine_colors.dart';
import '../domain/set_type.dart';
import 'db.dart';
import 'settings_repo.dart' show SettingsRepo;

class RoutineWithItems {
  const RoutineWithItems(this.routine, this.items);

  final Routine routine;
  final List<(RoutineExercise item, Exercise exercise)> items;
}

class RoutineRepo {
  RoutineRepo(this._db);

  final AppDatabase _db;

  /// Emits whenever routines, their items or the exercises change.
  Stream<List<RoutineWithItems>> watchAll() => _db
      .customSelect(
        'SELECT 1',
        readsFrom: {_db.routines, _db.routineExercises, _db.exercises},
      )
      .watch()
      .asyncMap((_) => _loadAll());

  Future<List<RoutineWithItems>> _loadAll() async {
    final routines = await (_db.select(
      _db.routines,
    )..orderBy([(r) => OrderingTerm.asc(r.sortOrder)])).get();
    await ensureRoutineColors();
    return [for (final r in routines) await _load(r)];
  }

  Future<RoutineWithItems> _load(Routine r) async {
    final q =
        _db.select(_db.routineExercises).join([
            innerJoin(
              _db.exercises,
              _db.exercises.id.equalsExp(_db.routineExercises.exerciseId),
            ),
          ])
          ..where(_db.routineExercises.routineId.equals(r.id))
          ..orderBy([OrderingTerm.asc(_db.routineExercises.position)]);
    final rows = await q.get();
    return RoutineWithItems(r, [
      for (final row in rows)
        (row.readTable(_db.routineExercises), row.readTable(_db.exercises)),
    ]);
  }

  Future<RoutineWithItems> get(int id) async => _load(
    await (_db.select(_db.routines)..where((r) => r.id.equals(id))).getSingle(),
  );

  Future<int> create(String name) async {
    final maxOrder = _db.routines.sortOrder.max();
    final row = await (_db.selectOnly(
      _db.routines,
    )..addColumns([maxOrder])).getSingle();
    final next = (row.read(maxOrder) ?? -1) + 1;
    final id = await _db
        .into(_db.routines)
        .insert(RoutinesCompanion.insert(name: name, sortOrder: next));
    await ensureRoutineColors();
    return id;
  }

  /// Gives every existing routine without a stored colour the lowest unused
  /// palette index, in id order. Runs in one transaction and never replaces a
  /// stored colour, so a concurrent swatch choice always wins.
  Future<void> ensureRoutineColors() => _db.transaction(() async {
    final stored = {
      for (final row in await (_db.select(
        _db.settings,
      )..where((s) => s.key.like('routine.color.%'))).get())
        row.key: int.tryParse(row.value),
    };
    final all = [
      for (final r in await (_db.select(
        _db.routines,
      )..orderBy([(r) => OrderingTerm.asc(r.id)])).get())
        r.id,
    ];
    final missing = [
      for (final id in all)
        if (stored[SettingsRepo.routineColorKey(id)] == null) id,
    ];
    if (missing.isEmpty) return;
    final used = {
      for (final id in all) ?stored[SettingsRepo.routineColorKey(id)],
    };
    for (final id in missing) {
      final index = autoColorIndex(used);
      used.add(index);
      await _db
          .into(_db.settings)
          .insert(
            SettingsCompanion.insert(
              key: SettingsRepo.routineColorKey(id),
              value: '$index',
            ),
            mode: InsertMode.insertOrIgnore,
          );
    }
  });

  Future<void> rename(int id, String name) => (_db.update(
    _db.routines,
  )..where((r) => r.id.equals(id))).write(RoutinesCompanion(name: Value(name)));

  Future<void> setTimesPerWeek(int id, int n) =>
      (_db.update(_db.routines)..where((r) => r.id.equals(id))).write(
        RoutinesCompanion(timesPerWeek: Value(n)),
      );

  Future<bool> containsExercise(int routineId, String exerciseId) async {
    final row =
        await (_db.select(_db.routineExercises)
              ..where(
                (i) =>
                    i.routineId.equals(routineId) &
                    i.exerciseId.equals(exerciseId),
              )
              ..limit(1))
            .getSingleOrNull();
    return row != null;
  }

  Future<int> addExercise(int routineId, String exerciseId) async {
    final ex = await (_db.select(
      _db.exercises,
    )..where((e) => e.id.equals(exerciseId))).getSingle();
    final maxPos = _db.routineExercises.position.max();
    final row =
        await (_db.selectOnly(_db.routineExercises)
              ..addColumns([maxPos])
              ..where(_db.routineExercises.routineId.equals(routineId)))
            .getSingle();
    final next = (row.read(maxPos) ?? -1) + 1;
    final timed = ex.setType == SetType.timed;
    final cardio = timed && ex.category == 'cardio';
    return _db
        .into(_db.routineExercises)
        .insert(
          RoutineExercisesCompanion.insert(
            routineId: routineId,
            exerciseId: exerciseId,
            position: next,
            targetSets: cardio ? 1 : 3,
            targetReps: Value(timed ? null : 10),
            targetSeconds: Value(cardio ? 600 : (timed ? 30 : null)),
            restSeconds: cardio ? 60 : 90,
          ),
        );
  }

  Future<void> updateItem(RoutineExercisesCompanion c) => (_db.update(
    _db.routineExercises,
  )..where((i) => i.id.equals(c.id.value))).write(c);

  Future<void> removeItem(int itemId) => (_db.delete(
    _db.routineExercises,
  )..where((i) => i.id.equals(itemId))).go();

  Future<void> reorder(int routineId, List<int> itemIdsInOrder) =>
      _db.transaction(() async {
        for (var i = 0; i < itemIdsInOrder.length; i++) {
          await (_db.update(_db.routineExercises)..where(
                (x) =>
                    x.id.equals(itemIdsInOrder[i]) &
                    x.routineId.equals(routineId),
              ))
              .write(RoutineExercisesCompanion(position: Value(i)));
        }
      });

  Future<void> delete(int id) => _db.transaction(() async {
    await (_db.delete(_db.routines)..where((r) => r.id.equals(id))).go();
    await (_db.delete(
      _db.settings,
    )..where((s) => s.key.equals(SettingsRepo.routineColorKey(id)))).go();
    await (_db.delete(
      _db.settings,
    )..where((s) => s.key.equals(SettingsRepo.estimateRatioKey(id)))).go();
  });
}
