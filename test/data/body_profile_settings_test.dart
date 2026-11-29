import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/domain/body_fat.dart';

void main() {
  late AppDatabase db;
  late SettingsRepo repo;
  setUp(() {
    db = AppDatabase.forTesting();
    repo = SettingsRepo(db);
  });
  tearDown(() => db.close());

  test('body profile defaults to unset, persists and streams', () async {
    final empty = await repo.bodyProfile();
    expect(empty.sex, isNull);
    expect(empty.heightCm, isNull);
    await repo.setBodyProfile(sex: Sex.female, heightCm: 165.5);
    final p = await repo.bodyProfile();
    expect(p.sex, Sex.female);
    expect(p.heightCm, 165.5);
    expect((await repo.watchBodyProfile().first).sex, Sex.female);
  });

  test('measurement roles persist and can be cleared', () async {
    expect((await repo.measurementRoles()).waist, isNull);
    await repo.setMeasurementRoles(
      const MeasurementRoles(waist: 2, hips: 4, neck: 7),
    );
    final r = await repo.measurementRoles();
    expect((r.waist, r.hips, r.neck), (2, 4, 7));
    expect((await repo.watchMeasurementRoles().first).neck, 7);
    await repo.setMeasurementRoles(const MeasurementRoles(waist: 3));
    final r2 = await repo.measurementRoles();
    expect((r2.waist, r2.hips, r2.neck), (3, null, null));
  });
}
