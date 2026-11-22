import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/measurement_repo.dart';

void main() {
  late AppDatabase db;
  late MeasurementRepo repo;

  setUp(() {
    db = AppDatabase.forTesting();
    repo = MeasurementRepo(db);
  });
  tearDown(() => db.close());

  Future<int> waistId() async => (await repo.watchActiveTypes().first)
      .firstWhere((t) => t.name == 'Waist')
      .id;

  test('seeded defaults are active in order', () async {
    final types = await repo.watchActiveTypes().first;
    expect(types.map((t) => t.name), [
      'Body weight',
      'Waist',
      'Chest',
      'Hips',
      'Arms',
      'Thighs',
    ]);
  });

  test('deactivated type keeps history', () async {
    final id = await waistId();
    await repo.record(id, 85, DateTime(2026, 1, 1));
    await repo.setActive(id, false);
    final active = await repo.watchActiveTypes().first;
    expect(active.any((t) => t.id == id), isFalse);
    final history = await repo.watchHistory(id).first;
    expect(history.map((m) => m.value), [85]);
  });

  test('latestPerType picks newest by takenAt', () async {
    final id = await waistId();
    await repo.record(id, 84, DateTime(2026, 2, 1));
    await repo.record(id, 90, DateTime(2026, 1, 1)); // older, inserted last
    final latest = await repo.latestPerType();
    expect(latest[id]!.value, 84);
  });

  test('history is ascending; update and delete entries', () async {
    final id = await waistId();
    await repo.record(id, 2, DateTime(2026, 2, 1));
    await repo.record(id, 1, DateTime(2026, 1, 1));
    var h = await repo.watchHistory(id).first;
    expect(h.map((m) => m.value), [1, 2]);
    await repo.updateEntry(h.first.id, value: 5, at: DateTime(2026, 3, 1));
    h = await repo.watchHistory(id).first;
    expect(h.map((m) => m.value), [2, 5]);
    await repo.deleteEntry(h.first.id);
    expect((await repo.watchHistory(id).first).map((m) => m.value), [5]);
  });

  test('addType appends and reorderTypes reorders', () async {
    await repo.addType('Neck');
    final all = await repo.watchAllTypes().first;
    expect(all.last.name, 'Neck');
    expect(all.last.unit, 'cm');
    final ids = all.map((t) => t.id).toList().reversed.toList();
    await repo.reorderTypes(ids);
    expect((await repo.watchAllTypes().first).map((t) => t.id), ids);
  });

  test('recordMany saves all values at one date', () async {
    final types = await repo.watchActiveTypes().first;
    await repo.recordMany({
      types[0].id: 80,
      types[1].id: 85,
    }, DateTime(2026, 4, 1));
    final latest = await repo.latestPerType();
    expect(latest[types[0].id]!.value, 80);
    expect(latest[types[1].id]!.takenAt, DateTime(2026, 4, 1));
    expect(latest[types[2].id], isNull);
  });
}
