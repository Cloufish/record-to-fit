import 'package:drift/drift.dart';

import '../domain/set_type.dart';
import 'db.dart';

const _flagKey = 'migration.cardioTimed.v1';

/// One-time: library cardio exercises that were seeded as weight x reps become
/// timed. Custom exercises and other set types are never touched. Guarded by a
/// settings flag so later user changes survive.
Future<void> migrateCardioTimed(AppDatabase db) => db.transaction(() async {
  final done = await (db.select(
    db.settings,
  )..where((s) => s.key.equals(_flagKey))).getSingleOrNull();
  if (done != null) return;
  await (db.update(db.exercises)..where(
        (e) =>
            e.category.equals('cardio') &
            e.isCustom.equals(false) &
            e.setType.equalsValue(SetType.weightReps),
      ))
      .write(const ExercisesCompanion(setType: Value(SetType.timed)));
  await db
      .into(db.settings)
      .insertOnConflictUpdate(
        SettingsCompanion.insert(key: _flagKey, value: 'true'),
      );
});
