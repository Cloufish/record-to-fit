import 'package:drift/drift.dart';

import '../domain/body_fat.dart';
import 'db.dart';
import 'settings_repo.dart';

const _flagKey = 'migration.bodyFat.v2';

/// One-time: adds a "Body fat %" measurement type (unit %) unless one named
/// "Body fat %" or "Body fat" exists, and assigns it to the body fat role when
/// that role is empty. Runs once, so later renames or re-picks survive.
Future<void> migrateBodyFatType(AppDatabase db) => db.transaction(() async {
  final done = await (db.select(
    db.settings,
  )..where((s) => s.key.equals(_flagKey))).getSingleOrNull();
  if (done != null) return;

  final types = await db.select(db.measurementTypes).get();
  int? id;
  for (final t in types) {
    final name = t.name.trim().toLowerCase();
    if (name == 'body fat %' || name == 'body fat') id = t.id;
  }
  if (id == null) {
    final maxOrder = db.measurementTypes.sortOrder.max();
    final row = await (db.selectOnly(
      db.measurementTypes,
    )..addColumns([maxOrder])).getSingle();
    id = await db
        .into(db.measurementTypes)
        .insert(
          MeasurementTypesCompanion.insert(
            name: 'Body fat %',
            unit: '%',
            sortOrder: (row.read(maxOrder) ?? -1) + 1,
          ),
        );
  }

  final settings = SettingsRepo(db);
  final r = await settings.measurementRoles();
  await settings.setMeasurementRoles(
    MeasurementRoles(
      waist: r.waist,
      hips: r.hips,
      neck: r.neck,
      bodyFat: r.bodyFat ?? id,
    ),
  );
  await db
      .into(db.settings)
      .insertOnConflictUpdate(
        SettingsCompanion.insert(key: _flagKey, value: 'true'),
      );
});
