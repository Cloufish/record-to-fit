import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/domain/muscles.dart';
import 'package:record_to_fit/domain/routine_import.dart';
import 'package:record_to_fit/domain/set_type.dart';

Exercise ex(
  String id,
  String name,
  SetType type, {
  bool archived = false,
  String? note,
}) => Exercise(
  id: id,
  name: name,
  category: 'strength',
  primaryMuscles: const [],
  secondaryMuscles: const [],
  instructions: const [],
  images: const [],
  setType: type,
  isCustom: false,
  archived: archived,
  note: note,
);

RoutineWithItems routine(int id, String name, {bool withBlock = false}) =>
    RoutineWithItems(
      Routine(id: id, name: name, timesPerWeek: 1, sortOrder: id),
      const [],
      withBlock
          ? [
              (
                RoutineBlock(
                  id: 1,
                  routineId: id,
                  position: 0,
                  blockRoutineId: 99,
                ),
                RoutineWithItems(
                  Routine(id: 99, name: 'x', timesPerWeek: 1, sortOrder: 99),
                  const [],
                ),
              ),
            ]
          : const [],
    );

void main() {
  final library = [
    ex('pullups', 'Pullups', SetType.bodyweightReps),
    ex('goblet', 'Goblet Squat', SetType.weightReps),
    ex('arm', 'Arm Circles', SetType.bodyweightReps),
    ex('plank', 'Plank', SetType.timed),
  ];

  test('the example file parses', () {
    final f = parseRoutineImport(
      File('docs/examples/claude-routines-home-gym.yaml').readAsStringSync(),
    );
    expect(
      [for (final r in f.routines) r.name],
      ['Pre-workout mobility', 'Post-workout stretch', 'Home full body'],
    );
    expect([for (final r in f.routines) r.lines.length], [9, 9, 13]);
    expect(f.newExercises, hasLength(4));
    final lsit = f.newExercises.last;
    expect(lsit.name, 'Parallette L-Sit');
    expect(lsit.type, SetType.timed);
    expect(lsit.primary, [Muscle.abdominals]);
    expect(f.routines[2].lines.first, isA<ImportBlockLine>());
    final goblet = f.routines[2].lines[3] as ImportExerciseLine;
    expect(goblet.exercise, 'Goblet Squat');
    expect(goblet.weightKg, 16);
    expect(goblet.restSeconds, 90);
  });

  test('a fenced block inside chat text is unwrapped', () {
    final f = parseRoutineImport('''
Here you go!
```yaml
routines:
  - name: A
    lines:
      - {exercise: Pullups, reps: 5}
```
Enjoy.''');
    final line = f.routines.single.lines.single as ImportExerciseLine;
    expect(line.sets, 3);
    expect(line.restSeconds, 90);
    expect(line.reps, 5);
  });

  test('bad values give a readable error', () {
    expect(
      () => parseRoutineImport('''
routines:
  - name: A
    lines:
      - {exercise: Pullups, sets: four}
'''),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          '"A" line 1 sets should be a whole number, not "four".',
        ),
      ),
    );
    expect(() => parseRoutineImport('hello'), throwsFormatException);
    expect(() => parseRoutineImport('routines: ['), throwsFormatException);
    expect(
      () => parseRoutineImport('routines:\n  - name: A\n'),
      throwsFormatException,
    );
  });

  test('names match ignoring case and punctuation', () {
    expect(normalizeExerciseName('Pull-Ups'), 'pullups');
    final p = resolveImport(
      parseRoutineImport('''
routines:
  - name: A
    lines:
      - {exercise: pull-ups, reps: 8}
      - {exercise: GOBLET squat, reps: 10, weight_kg: 20}
'''),
      exercises: library,
      routines: const [],
    );
    final lines = p.routines.single.lines.cast<ResolvedExerciseLine>();
    expect([for (final l in lines) l.exerciseId], ['pullups', 'goblet']);
    expect(p.toCreate, isEmpty);
    expect(p.canImport, isTrue);
  });

  test('unknown names are created once, described or inferred', () {
    final p = resolveImport(
      parseRoutineImport('''
routines:
  - name: A
    lines:
      - {exercise: Dead Hang, seconds_per_set: 40}
      - {exercise: Ring Row, reps: 10}
      - {exercise: Ring row, reps: 12}
      - {exercise: Weird Press, reps: 5, weight_kg: 30}
new_exercises:
  - {name: Dead Hang, type: timed, category: stretching, primary_muscles: [lats, wings]}
  - {name: Plank, type: timed}
'''),
      exercises: library,
      routines: const [],
    );
    expect(
      [for (final e in p.toCreate) e.name],
      ['Dead Hang', 'Ring Row', 'Weird Press'],
    );
    expect(p.toCreate[0].category, 'stretching');
    expect(p.toCreate[0].primary, [Muscle.lats]);
    expect(p.toCreate[0].described, isTrue);
    expect(p.toCreate[1].setType, SetType.bodyweightReps);
    expect(p.toCreate[1].described, isFalse);
    expect(p.toCreate[2].setType, SetType.weightReps);
    final lines = p.routines.single.lines.cast<ResolvedExerciseLine>();
    expect(lines[1].createIndex, lines[2].createIndex);
    expect(p.warnings, ['Unknown muscle "wings" on Dead Hang ignored.']);
  });

  test('seconds on a rep exercise and reps on a timed one set overrides', () {
    final p = resolveImport(
      parseRoutineImport('''
routines:
  - name: A
    lines:
      - {exercise: Arm Circles, seconds_per_set: 30}
      - {exercise: Plank, reps: 10}
      - {exercise: Plank}
'''),
      exercises: library,
      routines: const [],
    );
    final lines = p.routines.single.lines.cast<ResolvedExerciseLine>();
    expect(lineTypeOverride(lines[0]), SetType.timed);
    expect(lineTypeOverride(lines[1]), SetType.bodyweightReps);
    expect(lineTypeOverride(lines[2]), isNull);
    expect(lines[2].timed, isTrue);
  });

  test('a routine with an existing name replaces it by default', () {
    final file = parseRoutineImport('''
routines:
  - {name: push, lines: [{exercise: Pullups}]}
  - {name: Push, lines: [{exercise: Pullups}]}
  - {name: Legs, lines: [{exercise: Goblet Squat}]}
''');
    final existing = [routine(1, 'Push'), routine(2, 'Push (2)')];
    final p = resolveImport(file, exercises: library, routines: existing);
    expect([for (final r in p.routines) r.name], ['push', 'Push (3)', 'Legs']);
    expect([for (final r in p.routines) r.replacesRoutineId], [1, null, null]);
    // Only the first of a name offers the choice.
    expect([for (final r in p.routines) r.clashesWith], ['Push', null, null]);

    final kept = resolveImport(
      file,
      exercises: library,
      routines: existing,
      keepBoth: {'push'},
    );
    expect(
      [for (final r in kept.routines) r.name],
      ['push (3)', 'Push (4)', 'Legs'],
    );
    expect(kept.routines.first.replacesRoutineId, isNull);
    expect(kept.routines.first.clashesWith, 'Push');
  });

  test('a replaced routine used as a block cannot gain blocks', () {
    final warm = routine(3, 'Warm');
    final main = RoutineWithItems(
      Routine(id: 4, name: 'Main', timesPerWeek: 1, sortOrder: 4),
      const [],
      [
        (
          RoutineBlock(id: 9, routineId: 4, position: 0, blockRoutineId: 3),
          warm,
        ),
      ],
    );
    final cool = routine(5, 'Cool');
    final file = parseRoutineImport('''
routines:
  - {name: Warm, lines: [{linked_routine: Cool}, {exercise: Arm Circles}]}
''');
    final p = resolveImport(
      file,
      exercises: library,
      routines: [warm, main, cool],
    );
    expect(p.errors, [
      '"Warm" is used inside "Main", so it cannot link other routines.',
    ]);
    // Keeping both makes a new routine, which nothing links yet.
    expect(
      resolveImport(
        file,
        exercises: library,
        routines: [warm, main, cool],
        keepBoth: {'warm'},
      ).errors,
      isEmpty,
    );
    // Replacing Main in the same file drops its link to Warm.
    expect(
      resolveImport(
        parseRoutineImport('''
routines:
  - {name: Warm, lines: [{linked_routine: Cool}, {exercise: Arm Circles}]}
  - {name: Main, lines: [{exercise: Pullups}]}
'''),
        exercises: library,
        routines: [warm, main, cool],
      ).errors,
      isEmpty,
    );
  });

  test('linked routines: file first, then the app, with the block rules', () {
    final ok = resolveImport(
      parseRoutineImport('''
routines:
  - {name: Warm, lines: [{exercise: Arm Circles}]}
  - name: Main
    lines:
      - {linked_routine: warm}
      - {exercise: Pullups}
      - {linked_routine: Cool}
'''),
      exercises: library,
      routines: [routine(5, 'Cool')],
    );
    expect(ok.errors, isEmpty);
    final blocks = ok.routines[1].lines.whereType<ResolvedBlockLine>().toList();
    expect(blocks[0].fileRoutineIndex, 0);
    expect(blocks[1].existingRoutineId, 5);
    expect(ok.routines[1].exerciseLineCount, 1);

    final bad = resolveImport(
      parseRoutineImport('''
routines:
  - name: A
    lines: [{linked_routine: A}, {linked_routine: Missing}, {linked_routine: B}, {linked_routine: B}]
  - name: B
    lines: [{linked_routine: Nested}]
'''),
      exercises: library,
      routines: [routine(7, 'Nested', withBlock: true)],
    );
    expect(bad.canImport, isFalse);
    expect(bad.errors, [
      '"A" links itself.',
      '"A" links "Missing", which is not in the file or the app.',
      '"A" links "B", which links other routines itself.',
      '"A" links "B" twice.',
      '"B" links "Nested", which links other routines itself.',
    ]);
  });

  test('instructions list the exercise names', () {
    final text = claudeInstructions(['Pullups', 'Plank']);
    expect(text, contains('Pullups; Plank'));
    expect(text, contains('routines.yaml'));
    expect(text, contains('My routines: (none yet)'));
    expect(
      claudeInstructions(const [], routineNames: ['Push', 'Legs']),
      contains('My routines: Push; Legs'),
    );
  });

  group('notes', () {
    const file = '''
routines:
  - name: A
    lines:
      - {exercise: Pullups, sets: 3, reps: 8, note: "  Full hang  "}
      - {exercise: Pullups, sets: 1, reps: 5, note: Second cue loses}
      - {exercise: Plank, sets: 1, seconds_per_set: 30, cue: Squeeze glutes}
      - {exercise: Ring Row, sets: 3, reps: 10, note: Line cue}
      - {exercise: L-Sit, sets: 3, seconds_per_set: 15, note: Line cue}
      - {exercise: Dips, sets: 3, reps: 8, note: "   "}
new_exercises:
  - {name: L-Sit, type: timed, note: Described cue wins}
''';

    test('parse trims notes and reads cue as a synonym', () {
      final lines = parseRoutineImport(file).routines.single.lines
          .cast<ImportExerciseLine>();
      expect(lines.first.note, 'Full hang');
      expect(lines[2].note, 'Squeeze glutes');
      expect(lines.last.note, isNull);
      expect(
        parseRoutineImport(file).newExercises.single.note,
        'Described cue wins',
      );
    });

    test('one note per exercise; the owner\'s own note is kept', () {
      final p = resolveImport(
        parseRoutineImport(file),
        exercises: [
          ex('pullups', 'Pullups', SetType.bodyweightReps),
          ex('plank', 'Plank', SetType.timed, note: 'Mine'),
          ex('dips', 'Dips', SetType.bodyweightReps),
        ],
        routines: const [],
      );
      final got = {for (final n in p.notes) n.exerciseName: n.text};
      expect(got, {
        'L-Sit': 'Described cue wins',
        'Pullups': 'Full hang',
        'Ring Row': 'Line cue',
      });
      expect(
        p.notes.firstWhere((n) => n.exerciseName == 'Pullups').exerciseId,
        'pullups',
      );
      expect(
        p.notes.firstWhere((n) => n.exerciseName == 'Ring Row').createIndex,
        isNotNull,
      );
    });

    test('the example in the instructions is a valid file with notes', () {
      final text = claudeInstructions(const ['Pullups', 'Goblet Squat']);
      final parsed = parseRoutineImport(text);
      expect(parsed.routines, hasLength(2));
      final pull = parsed.routines[1].lines
          .whereType<ImportExerciseLine>()
          .firstWhere((l) => l.exercise == 'Pullups');
      expect(pull.note, 'Full hang at the bottom, chest to the bar');
      expect(parsed.newExercises.single.note, isNotNull);
    });
  });
}
