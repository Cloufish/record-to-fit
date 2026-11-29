import 'package:drift/drift.dart';

import '../domain/body_fat.dart';
import 'db.dart';
import 'settings_repo.dart';

const _flagKey = 'migration.bodyProfile.v1';

/// One-time: assigns the waist, hips and neck roles to the seeded measurement
/// types (matched by name, case-insensitive) and adds a "Neck" (cm) type unless
/// one exists. Later renames or re-picks survive because it runs only once.
Future<void> migrateBodyProfile(AppDatabase db) => db.transaction(() async {
  final done = await (db.select(
    db.settings,
  )..where((s) => s.key.equals(_flagKey))).getSingleOrNull();
  if (done != null) return;

  final types = await db.select(db.measurementTypes).get();
  int? idNamed(String name) {
    for (final t in types) {
      if (t.name.trim().toLowerCase() == name) return t.id;
    }
    return null;
  }

  var neck = idNamed('neck');
  if (neck == null) {
    final maxOrder = db.measurementTypes.sortOrder.max();
    final row = await (db.selectOnly(
      db.measurementTypes,
    )..addColumns([maxOrder])).getSingle();
    neck = await db
        .into(db.measurementTypes)
        .insert(
          MeasurementTypesCompanion.insert(
            name: 'Neck',
            unit: 'cm',
            sortOrder: (row.read(maxOrder) ?? -1) + 1,
          ),
        );
  }

  final settings = SettingsRepo(db);
  final current = await settings.measurementRoles();
  await settings.setMeasurementRoles(
    MeasurementRoles(
      waist: current.waist ?? idNamed('waist'),
      hips: current.hips ?? idNamed('hips'),
      neck: current.neck ?? neck,
      bodyFat: current.bodyFat,
    ),
  );
  await db
      .into(db.settings)
      .insertOnConflictUpdate(
        SettingsCompanion.insert(key: _flagKey, value: 'true'),
      );
});
