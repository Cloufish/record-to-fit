import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/body_profile_migration.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/measurement_repo.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/domain/body_fat.dart';

void main() {
  late AppDatabase db;
  late MeasurementRepo repo;
  late SettingsRepo settings;

  setUp(() {
    db = AppDatabase.forTesting();
    repo = MeasurementRepo(db);
    settings = SettingsRepo(db);
  });
  tearDown(() => db.close());

  Future<List<MeasurementType>> types() => repo.watchAllTypes().first;

  Future<void> rename(String from, String to) =>
      (db.update(db.measurementTypes)..where((t) => t.name.equals(from))).write(
        MeasurementTypesCompanion(name: Value(to)),
      );

  test('maps roles from seeded types and creates Neck once', () async {
    await migrateBodyProfile(db);
    final all = await types();
    final byName = {for (final t in all) t.name: t.id};
    final roles = await settings.measurementRoles();
    expect(roles.waist, byName['Waist']);
    expect(roles.hips, byName['Hips']);
    expect(roles.neck, byName['Neck']);
    final neck = all.firstWhere((t) => t.name == 'Neck');
    expect(neck.unit, 'cm');
    expect(neck.active, isTrue);
  });

  test('is idempotent and keeps roles the user re-picked', () async {
    await migrateBodyProfile(db);
    final chest = (await types()).firstWhere((t) => t.name == 'Chest').id;
    await settings.setMeasurementRoles(MeasurementRoles(waist: chest));
    await migrateBodyProfile(db);
    expect((await types()).where((t) => t.name == 'Neck'), hasLength(1));
    expect((await settings.measurementRoles()).waist, chest);
  });

  test('an existing Neck type (any case) is mapped, not duplicated', () async {
    final id = await repo.addType('NECK');
    await migrateBodyProfile(db);
    expect(
      (await types()).where((t) => t.name.toLowerCase() == 'neck'),
      hasLength(1),
    );
    expect((await settings.measurementRoles()).neck, id);
  });

  test('a seeded type already renamed leaves that role unmapped', () async {
    await rename('Waist', 'Belly');
    await migrateBodyProfile(db);
    expect((await settings.measurementRoles()).waist, isNull);
  });

  test('role keeps pointing at a type renamed after migration', () async {
    await migrateBodyProfile(db);
    final waist = (await settings.measurementRoles()).waist!;
    await rename('Waist', 'Belly');
    await migrateBodyProfile(db);
    expect((await settings.measurementRoles()).waist, waist);
  });
}
