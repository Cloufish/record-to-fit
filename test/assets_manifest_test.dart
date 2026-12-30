import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/domain/muscles.dart';

void main() {
  test(
    'no exercise pictures are bundled: the dataset ones are not licensed',
    () {
      final list = jsonDecode(
        File('assets/exercises/exercises.json').readAsStringSync(),
      ) as List;
      expect(list, hasLength(876));
      expect(
        list.where((e) => ((e as Map)['images'] as List).isNotEmpty),
        isEmpty,
      );
      expect(Directory('assets/exercises/img').existsSync(), isFalse);
      expect(
        File('pubspec.yaml').readAsStringSync(),
        isNot(contains('assets/exercises/img')),
      );
    },
  );

  test('every exercise has a muscle for the body map to show', () {
    final list = jsonDecode(
      File('assets/exercises/exercises.json').readAsStringSync(),
    ) as List;
    final without = [
      for (final e in list.cast<Map>())
        if (!(e['primaryMuscles'] as List).any(
          (m) => Muscle.fromDb(m as String) != null,
        ))
          e['id'],
    ];
    expect(without, isEmpty);
  });

  test('popularity.json only lists real exercises with 4 or 5 stars', () {
    final ids = {
      for (final e in jsonDecode(
        File('assets/exercises/exercises.json').readAsStringSync(),
      ) as List)
        (e as Map)['id'] as String,
    };
    final curated = jsonDecode(
      File('assets/exercises/popularity.json').readAsStringSync(),
    ) as Map;
    expect(curated.length, greaterThanOrEqualTo(100));
    expect(curated.keys.where((k) => !ids.contains(k)), isEmpty);
    expect(curated.values.every((v) => v == 4 || v == 5), isTrue);
    expect(
      File('pubspec.yaml')
          .readAsStringSync()
          .contains('assets/exercises/popularity.json'),
      isTrue,
    );
  });

  test('routine_phase.json is declared in pubspec.yaml', () {
    expect(
      File('pubspec.yaml')
          .readAsStringSync()
          .contains('assets/exercises/routine_phase.json'),
      isTrue,
    );
  });
}
