import 'package:drift/drift.dart';

import '../domain/routine_colors.dart';
import '../domain/set_type.dart';
import 'db.dart';
import 'settings_repo.dart' show SettingsRepo;

class RoutineWithItems {
  const RoutineWithItems(this.routine, this.items, [this.blocks = const []]);

  final Routine routine;

  /// The routine's own exercise lines, in position order.
  final List<(RoutineExercise item, Exercise exercise)> items;

  /// Linked routines, in position order, each loaded one level deep (a linked
  /// routine never has blocks of its own).
  final List<(RoutineBlock block, RoutineWithItems linked)> blocks;
}

/// One line of a routine: an exercise or a linked routine.
sealed class RoutineLine {
  const RoutineLine();

  int get position;
}

class ExerciseLine extends RoutineLine {
  const ExerciseLine(this.item, this.exercise);

  final RoutineExercise item;
  final Exercise exercise;

  @override
  int get position => item.position;
}

class BlockLine extends RoutineLine {
  const BlockLine(this.block, this.linked);

  final RoutineBlock block;
  final RoutineWithItems linked;

  @override
  int get position => block.position;
}

/// The routine's exercise lines and blocks merged into one list by position.
/// Ties are deterministic: an exercise comes before a block, then by id.
List<RoutineLine> linesOf(RoutineWithItems r) =>
    [
      for (final (item, exercise) in r.items) ExerciseLine(item, exercise),
      for (final (block, linked) in r.blocks) BlockLine(block, linked),
    ]..sort((a, b) {
      final byPosition = a.position.compareTo(b.position);
      if (byPosition != 0) return byPosition;
      final byKind = (a is BlockLine ? 1 : 0).compareTo(b is BlockLine ? 1 : 0);
      if (byKind != 0) return byKind;
      return _lineId(a).compareTo(_lineId(b));
    });

int _lineId(RoutineLine l) => switch (l) {
  ExerciseLine(:final item) => item.id,
  BlockLine(:final block) => block.id,
};

/// How many exercises a workout from [r] contains: its own plus its blocks'.
int expandedExerciseCount(RoutineWithItems r) =>
    r.items.length + r.blocks.fold(0, (n, b) => n + b.$2.items.length);

/// Total target sets of a workout from [r], blocks included.
int expandedSetCount(RoutineWithItems r) =>
    r.items.fold<int>(0, (n, e) => n + e.$1.targetSets) +
    r.blocks.fold<int>(
      0,
      (n, b) => n + b.$2.items.fold<int>(0, (m, e) => m + e.$1.targetSets),
    );

class RoutineRepo {
  RoutineRepo(this._db);

  final AppDatabase _db;

  /// Emits whenever routines, their items or the exercises change.
  Stream<List<RoutineWithItems>> watchAll() => _db
      .customSelect(
        'SELECT 1',
        readsFrom: {
          _db.routines,
          _db.routineExercises,
          _db.routineBlocks,
          _db.exercises,
        },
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

  Future<RoutineWithItems> _load(Routine r, {bool withBlocks = true}) async {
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
    final blocks = <(RoutineBlock, RoutineWithItems)>[];
    if (withBlocks) {
      final blockRows =
          await (_db.select(_db.routineBlocks)
                ..where((b) => b.routineId.equals(r.id))
                ..orderBy([(b) => OrderingTerm.asc(b.position)]))
              .get();
      for (final b in blockRows) {
        final linked = await (_db.select(
          _db.routines,
        )..where((x) => x.id.equals(b.blockRoutineId))).getSingleOrNull();
        if (linked != null) {
          blocks.add((b, await _load(linked, withBlocks: false)));
        }
      }
    }
    return RoutineWithItems(r, [
      for (final row in rows)
        (row.readTable(_db.routineExercises), row.readTable(_db.exercises)),
    ], blocks);
  }

  /// The next free position in the routine's shared exercise/block ordering.
  Future<int> _nextPosition(int routineId) async {
    final ex = _db.routineExercises.position.max();
    final bl = _db.routineBlocks.position.max();
    final exRow =
        await (_db.selectOnly(_db.routineExercises)
              ..addColumns([ex])
              ..where(_db.routineExercises.routineId.equals(routineId)))
            .getSingle();
    final blRow =
        await (_db.selectOnly(_db.routineBlocks)
              ..addColumns([bl])
              ..where(_db.routineBlocks.routineId.equals(routineId)))
            .getSingle();
    final a = exRow.read(ex) ?? -1;
    final b = blRow.read(bl) ?? -1;
    return (a > b ? a : b) + 1;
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
    final next = await _nextPosition(routineId);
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

  /// Writes several line updates in one transaction.
  Future<void> updateItems(List<RoutineExercisesCompanion> cs) =>
      _db.transaction(() async {
        for (final c in cs) {
          await updateItem(c);
        }
      });

  Future<void> removeItem(int itemId) => (_db.delete(
    _db.routineExercises,
  )..where((i) => i.id.equals(itemId))).go();

  /// Writes [order] back as the routine's positions 0..n-1, exercise lines
  /// and blocks in one ordering.
  Future<void> reorder(int routineId, List<RoutineLine> order) =>
      _db.transaction(() async {
        for (var i = 0; i < order.length; i++) {
          switch (order[i]) {
            case ExerciseLine(:final item):
              await (_db.update(_db.routineExercises)..where(
                    (x) => x.id.equals(item.id) & x.routineId.equals(routineId),
                  ))
                  .write(RoutineExercisesCompanion(position: Value(i)));
            case BlockLine(:final block):
              await (_db.update(_db.routineBlocks)..where(
                    (x) =>
                        x.id.equals(block.id) & x.routineId.equals(routineId),
                  ))
                  .write(RoutineBlocksCompanion(position: Value(i)));
          }
        }
      });

  /// Routines that use [routineId] as a block, in list order.
  Future<List<Routine>> parentsOf(int routineId) async {
    final q =
        _db.select(_db.routines).join([
            innerJoin(
              _db.routineBlocks,
              _db.routineBlocks.routineId.equalsExp(_db.routines.id),
            ),
          ])
          ..where(_db.routineBlocks.blockRoutineId.equals(routineId))
          ..orderBy([OrderingTerm.asc(_db.routines.sortOrder)]);
    return [for (final row in await q.get()) row.readTable(_db.routines)];
  }

  /// Links [blockRoutineId] into [routineId] at the end. Blocks are one level
  /// deep: a routine with blocks can't be linked, and a linked routine can't
  /// gain blocks. Throws [ArgumentError] for a self-link, a duplicate or a
  /// depth violation.
  Future<int> addBlock(int routineId, int blockRoutineId) =>
      _db.transaction(() async {
        if (routineId == blockRoutineId) {
          throw ArgumentError('A routine cannot contain itself');
        }
        Future<bool> exists(
          Expression<bool> Function($RoutineBlocksTable b) where,
        ) async =>
            (await (_db.select(_db.routineBlocks)
                  ..where(where)
                  ..limit(1))
                .getSingleOrNull()) !=
            null;
        if (await exists(
          (b) =>
              b.routineId.equals(routineId) &
              b.blockRoutineId.equals(blockRoutineId),
        )) {
          throw ArgumentError('That routine is already linked here');
        }
        if (await exists((b) => b.routineId.equals(blockRoutineId))) {
          throw ArgumentError('A routine that has blocks cannot be a block');
        }
        if (await exists((b) => b.blockRoutineId.equals(routineId))) {
          throw ArgumentError('A routine used as a block cannot have blocks');
        }
        return _db
            .into(_db.routineBlocks)
            .insert(
              RoutineBlocksCompanion.insert(
                routineId: routineId,
                position: await _nextPosition(routineId),
                blockRoutineId: blockRoutineId,
              ),
            );
      });

  Future<void> removeBlock(int blockId) =>
      (_db.delete(_db.routineBlocks)..where((b) => b.id.equals(blockId))).go();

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
