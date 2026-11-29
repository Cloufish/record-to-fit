import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/domain/body_fat.dart';
import 'package:record_to_fit/data/body_fat_migration.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/measurement_repo.dart';
import 'package:record_to_fit/data/settings_repo.dart';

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

  test('adds a Body fat % type in % and maps the role', () async {
    await migrateBodyFatType(db);
    final t = (await types()).where((t) => t.name == 'Body fat %').single;
    expect(t.unit, '%');
    expect((await settings.measurementRoles()).bodyFat, t.id);
  });

  test('is idempotent', () async {
    await migrateBodyFatType(db);
    await migrateBodyFatType(db);
    expect((await types()).where((t) => t.name == 'Body fat %'), hasLength(1));
  });

  test(
    'an existing Body fat type (any case) is mapped, not duplicated',
    () async {
      final id = await repo.addType('body fat', unit: '%');
      await migrateBodyFatType(db);
      expect(
        (await types()).where(
          (t) => t.name.toLowerCase().startsWith('body fat'),
        ),
        hasLength(1),
      );
      expect((await settings.measurementRoles()).bodyFat, id);
    },
  );

  test('keeps other roles and a role the user already picked', () async {
    final chest = (await types()).firstWhere((t) => t.name == 'Chest').id;
    final waist = (await types()).firstWhere((t) => t.name == 'Waist').id;
    await settings.setMeasurementRoles(
      MeasurementRoles(waist: waist, bodyFat: chest),
    );
    await migrateBodyFatType(db);
    final r = await settings.measurementRoles();
    expect(r.bodyFat, chest);
    expect(r.waist, waist);
  });
}
