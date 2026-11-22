import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/seed.dart';
import 'package:record_to_fit/domain/set_type.dart';

void main() {
  final fixture = File('test/fixtures/exercises_sample.json')
      .readAsStringSync();

  test('seeds library with default set types', () async {
    final db = AppDatabase.forTesting();
    addTearDown(db.close);
    expect(await seedLibrary(db, fixture), 3);
    final plank = await (db.select(
      db.exercises,
    )..where((e) => e.name.equals('Plank'))).getSingle();
    expect(plank.setType, SetType.timed);
    expect(plank.isCustom, isFalse);
  });

  test('reseeding is idempotent and keeps user changes', () async {
    final db = AppDatabase.forTesting();
    addTearDown(db.close);
    await seedLibrary(db, fixture);
    await (db.update(db.exercises)..where((e) => e.name.equals('Pushups')))
        .write(const ExercisesCompanion(setType: Value(SetType.weightReps)));
    expect(await seedLibrary(db, fixture), 0);
    final p = await (db.select(
      db.exercises,
    )..where((e) => e.name.equals('Pushups'))).getSingle();
    expect(p.setType, SetType.weightReps);
  });
}
