import 'dart:io';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../domain/muscles.dart';
import '../domain/set_type.dart';
import 'db.dart';

class ExerciseRepo {
  ExerciseRepo(this._db, this._appDocs);

  final AppDatabase _db;
  final Directory _appDocs;

  Stream<List<Exercise>> watchAll({bool includeArchived = false}) {
    final q = _db.select(_db.exercises);
    if (!includeArchived) q.where((e) => e.archived.equals(false));
    q.orderBy([(e) => OrderingTerm.asc(e.name)]);
    return q.watch();
  }

  Future<Exercise> get(String id) =>
      (_db.select(_db.exercises)..where((e) => e.id.equals(id))).getSingle();

  Future<String> createCustom({
    required String name,
    required List<Muscle> primary,
    List<Muscle> secondary = const [],
    String? equipment,
    required SetType setType,
    String? photoPath,
    String category = 'strength',
  }) async {
    final id = 'custom_${const Uuid().v4()}';
    final images = <String>[];
    if (photoPath != null) {
      final dir = Directory('${_appDocs.path}/custom_exercises')
        ..createSync(recursive: true);
      final dest = File('${dir.path}/${const Uuid().v4()}.jpg');
      await File(photoPath).copy(dest.path);
      images.add('file:${dest.path}');
    }
    await _db
        .into(_db.exercises)
        .insert(
          ExercisesCompanion.insert(
            id: id,
            name: name,
            category: category,
            equipment: Value(equipment),
            primaryMuscles: primary.map((m) => m.dbName).toList(),
            secondaryMuscles: secondary.map((m) => m.dbName).toList(),
            instructions: const [],
            images: images,
            setType: setType,
            isCustom: true,
          ),
        );
    return id;
  }

  Future<void> setSetType(String id, SetType t) =>
      (_db.update(_db.exercises)..where((e) => e.id.equals(id))).write(
        ExercisesCompanion(setType: Value(t)),
      );

  /// Saves the owner's note for the exercise; blank text clears it.
  Future<void> setNote(String id, String? note) {
    final text = note?.trim();
    return (_db.update(_db.exercises)..where((e) => e.id.equals(id))).write(
      ExercisesCompanion(note: Value((text?.isEmpty ?? true) ? null : text)),
    );
  }

  /// The exercise's note as it changes; null when there is none.
  Stream<String?> watchNote(String id) => (_db.select(
    _db.exercises,
  )..where((e) => e.id.equals(id))).watchSingleOrNull().map((e) => e?.note);

  /// Hard-deletes an unused custom exercise; archives it if it has history or
  /// is referenced by a routine. Library (non-custom) exercises are untouched.
  Future<void> deleteCustom(String id) async {
    final e = await get(id);
    if (!e.isCustom) return;
    final sets =
        await (_db.select(_db.workoutSets)
              ..where((s) => s.exerciseId.equals(id))
              ..limit(1))
            .get();
    final routines =
        await (_db.select(_db.routineExercises)
              ..where((r) => r.exerciseId.equals(id))
              ..limit(1))
            .get();
    if (sets.isEmpty && routines.isEmpty) {
      await (_db.delete(_db.exercises)..where((x) => x.id.equals(id))).go();
      for (final img in e.images) {
        if (img.startsWith('file:')) {
          final f = File(img.substring(5));
          if (f.existsSync()) f.deleteSync();
        }
      }
    } else {
      await (_db.update(_db.exercises)..where((x) => x.id.equals(id))).write(
        const ExercisesCompanion(archived: Value(true)),
      );
    }
  }
}
