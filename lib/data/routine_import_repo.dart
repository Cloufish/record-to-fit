import 'dart:io';

import 'package:drift/drift.dart';

import '../domain/routine_import.dart';
import 'db.dart';
import 'exercise_repo.dart';
import 'routine_repo.dart';

/// Writes [preview] in one transaction: the new exercises, then every
/// routine (new, or an existing one whose contents are replaced), then
/// their lines in file order. Returns the routine ids in file order.
/// Nothing is written if any step fails.
Future<List<int>> applyImport(
  AppDatabase db,
  Directory docs,
  ImportPreview preview, {
  Future<void> Function()? beforeLines,
}) {
  if (!preview.canImport) {
    throw StateError('The import has errors: ${preview.errors.first}');
  }
  final exercises = ExerciseRepo(db, docs);
  final routines = RoutineRepo(db);
  return db.transaction(() async {
    final createdIds = <String>[
      for (final e in preview.toCreate)
        await exercises.createCustom(
          name: e.name,
          primary: e.primary,
          secondary: e.secondary,
          equipment: e.equipment,
          setType: e.setType,
          category: e.category,
        ),
    ];
    for (final n in preview.notes) {
      await exercises.setNote(
        n.exerciseId ?? createdIds[n.createIndex!],
        n.text,
      );
    }
    final routineIds = <int>[];
    for (final r in preview.routines) {
      final int id;
      if (r.replacesRoutineId case final existing?) {
        // Same routine, new contents: its own lines and blocks go; routines
        // linking it, its workouts, plan days and colour stay attached.
        id = existing;
        await (db.delete(
          db.routineExercises,
        )..where((x) => x.routineId.equals(id))).go();
        await (db.delete(
          db.routineBlocks,
        )..where((b) => b.routineId.equals(id))).go();
        await routines.rename(id, r.name);
      } else {
        id = await routines.create(r.name);
      }
      await routines.setTimesPerWeek(id, r.timesPerWeek);
      routineIds.add(id);
    }
    await beforeLines?.call();
    for (var i = 0; i < preview.routines.length; i++) {
      final routineId = routineIds[i];
      for (final line in preview.routines[i].lines) {
        switch (line) {
          case ResolvedExerciseLine():
            final exerciseId = line.exerciseId ?? createdIds[line.createIndex!];
            final itemId = await routines.addExercise(routineId, exerciseId);
            final l = line.line;
            await routines.updateItem(
              RoutineExercisesCompanion(
                id: Value(itemId),
                targetSets: Value(l.sets),
                restSeconds: Value(l.restSeconds),
                setType: Value(lineTypeOverride(line)),
                targetReps: line.timed ? const Value.absent() : Value(l.reps),
                targetSeconds: line.timed
                    ? Value(l.seconds ?? 30)
                    : const Value.absent(),
                targetWeightKg: line.timed
                    ? const Value(null)
                    : Value(l.weightKg),
              ),
            );
          case ResolvedBlockLine():
            await routines.addBlock(
              routineId,
              line.existingRoutineId ?? routineIds[line.fileRoutineIndex!],
            );
        }
      }
    }
    return routineIds;
  });
}
