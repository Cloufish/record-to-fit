import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/measurement_repo.dart';
import 'package:record_to_fit/domain/body_fat.dart';

void main() {
  late AppDatabase db;
  late MeasurementRepo repo;
  late int waist, neck, hips;

  setUp(() async {
    db = AppDatabase.forTesting();
    repo = MeasurementRepo(db);
    final types = await repo.watchAllTypes().first;
    waist = types.firstWhere((t) => t.name == 'Waist').id;
    hips = types.firstWhere((t) => t.name == 'Hips').id;
    neck = await repo.addType('Neck');
  });
  tearDown(() => db.close());

  MeasurementRoles roles() =>
      MeasurementRoles(waist: waist, hips: hips, neck: neck);

  test('uses the latest entry per type per local day', () async {
    await repo.record(waist, 90, DateTime(2026, 5, 1, 8));
    await repo.record(waist, 86, DateTime(2026, 5, 1, 20));
    await repo.record(neck, 38, DateTime(2026, 5, 1, 9));
    final series = await repo.bodyFatSeries(
      sex: Sex.male,
      heightCm: 178,
      roles: roles(),
    );
    expect(series, hasLength(1));
    expect(series.single.$1, DateTime(2026, 5, 1));
    expect(
      series.single.$2,
      closeTo(
        navyBodyFat(sex: Sex.male, heightCm: 178, waistCm: 86, neckCm: 38)!,
        1e-9,
      ),
    );
  });

  test('skips days missing an input, and invalid days', () async {
    await repo.record(waist, 86, DateTime(2026, 5, 1));
    await repo.record(neck, 38, DateTime(2026, 5, 2)); // other day
    await repo.record(waist, 80, DateTime(2026, 5, 3));
    await repo.record(neck, 80, DateTime(2026, 5, 3)); // waist <= neck
    await repo.record(waist, 84, DateTime(2026, 5, 4));
    await repo.record(neck, 37, DateTime(2026, 5, 4));
    final series = await repo.bodyFatSeries(
      sex: Sex.male,
      heightCm: 178,
      roles: roles(),
    );
    expect(series.map((e) => e.$1), [DateTime(2026, 5, 4)]);
  });

  test('female needs hips; hidden types are still used', () async {
    await repo.record(waist, 71, DateTime(2026, 5, 1));
    await repo.record(neck, 34, DateTime(2026, 5, 1));
    expect(
      await repo.bodyFatSeries(sex: Sex.female, heightCm: 165, roles: roles()),
      isEmpty,
    );
    await repo.record(hips, 97, DateTime(2026, 5, 1));
    await repo.setActive(hips, false);
    final series = await repo.bodyFatSeries(
      sex: Sex.female,
      heightCm: 165,
      roles: roles(),
    );
    expect(series, hasLength(1));
    expect(
      series.single.$2,
      closeTo(
        navyBodyFat(
          sex: Sex.female,
          heightCm: 165,
          waistCm: 71,
          neckCm: 34,
          hipCm: 97,
        )!,
        1e-9,
      ),
    );
  });

  test('unassigned role gives an empty series; oldest day first', () async {
    await repo.record(waist, 86, DateTime(2026, 5, 2));
    await repo.record(neck, 38, DateTime(2026, 5, 2));
    await repo.record(waist, 87, DateTime(2026, 4, 2));
    await repo.record(neck, 38, DateTime(2026, 4, 2));
    expect(
      await repo.bodyFatSeries(
        sex: Sex.male,
        heightCm: 178,
        roles: MeasurementRoles(waist: waist),
      ),
      isEmpty,
    );
    final series = await repo.bodyFatSeries(
      sex: Sex.male,
      heightCm: 178,
      roles: roles(),
    );
    expect(series.map((e) => e.$1), [
      DateTime(2026, 4, 2),
      DateTime(2026, 5, 2),
    ]);
  });

  test(
    'valueSeries gives the latest value per local day, oldest first',
    () async {
      await repo.record(waist, 90, DateTime(2026, 5, 2, 8));
      await repo.record(waist, 88, DateTime(2026, 5, 1, 8));
      await repo.record(waist, 86, DateTime(2026, 5, 1, 20));
      await repo.record(neck, 38, DateTime(2026, 5, 1, 9));
      expect(await repo.valueSeries(waist), [
        (DateTime(2026, 5, 1), 86.0),
        (DateTime(2026, 5, 2), 90.0),
      ]);
      expect(await repo.valueSeries(null), isEmpty);
    },
  );
}
