import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/domain/routine_phase.dart';

void main() {
  final ids = {
    for (final e in jsonDecode(
      File('assets/exercises/exercises.json').readAsStringSync(),
    ) as List)
      (e as Map)['id'] as String: e['category'] as String,
  };
  final raw = jsonDecode(
    File('assets/exercises/routine_phase.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  test('phasesFor returns tags or empty', () {
    final tags = {
      'a': {RoutinePhase.warmup},
    };
    expect(phasesFor('a', tags), {RoutinePhase.warmup});
    expect(phasesFor('b', tags), isEmpty);
  });

  test('categoryLabel names every category', () {
    expect(categoryLabel('olympic weightlifting'), 'Olympic weightlifting');
    expect(categoryLabel('stretching'), 'Stretching');
    expect(categoryLabel('strongman'), 'Strongman');
  });

  test('asset: ids exist, values valid, cardio warm-up, enough cool-downs', () {
    expect(raw.keys.where((k) => !ids.containsKey(k)), isEmpty);
    for (final v in raw.values) {
      expect(
        (v as List).every((p) => p == 'warmup' || p == 'cooldown'),
        isTrue,
      );
    }
    final tags = parseRoutinePhaseTags(raw);
    for (final e in ids.entries.where((e) => e.value == 'cardio')) {
      expect(tags[e.key], contains(RoutinePhase.warmup), reason: e.key);
    }
    expect(
      tags.values.where((s) => s.contains(RoutinePhase.cooldown)).length,
      greaterThanOrEqualTo(80),
    );
  });
}
