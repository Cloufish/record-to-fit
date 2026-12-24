import 'package:yaml/yaml.dart';

import '../data/db.dart';
import '../data/routine_repo.dart';
import 'muscles.dart';
import 'routine_set_type.dart';
import 'set_type.dart';

// ---------------------------------------------------------------------------
// Parsed file
// ---------------------------------------------------------------------------

sealed class ImportLine {
  const ImportLine();
}

class ImportExerciseLine extends ImportLine {
  const ImportExerciseLine({
    required this.exercise,
    required this.sets,
    required this.restSeconds,
    this.reps,
    this.seconds,
    this.weightKg,
    this.note,
  });

  final String exercise;
  final int sets;
  final int? reps;
  final int? seconds;
  final double? weightKg;
  final int restSeconds;

  /// A form cue for the exercise (becomes its note unless it has one).
  final String? note;
}

class ImportBlockLine extends ImportLine {
  const ImportBlockLine(this.routine);
  final String routine;
}

class ImportRoutine {
  const ImportRoutine(this.name, this.timesPerWeek, this.lines);
  final String name;
  final int timesPerWeek;
  final List<ImportLine> lines;
}

class ImportNewExercise {
  const ImportNewExercise({
    required this.name,
    this.type,
    this.category,
    this.equipment,
    this.primary = const [],
    this.secondary = const [],
    this.note,
  });

  final String name;
  final SetType? type;
  final String? category;
  final String? equipment;
  final List<Muscle> primary;
  final List<Muscle> secondary;
  final String? note;
}

class RoutineImport {
  const RoutineImport(this.routines, this.newExercises, this.warnings);
  final List<ImportRoutine> routines;
  final List<ImportNewExercise> newExercises;
  final List<String> warnings;
}

final _fence = RegExp(r'```[a-zA-Z]*[ \t]*\r?\n([\s\S]*?)```');

/// Reads a routine file written by Claude (YAML or JSON, optionally inside a
/// ``` fence). Throws a [FormatException] with a readable message.
RoutineImport parseRoutineImport(String text) {
  final fenced = _fence.firstMatch(text);
  final body = fenced != null ? fenced.group(1)! : text;
  Object? root;
  try {
    root = loadYaml(body);
  } on YamlException catch (e) {
    throw FormatException('Not valid YAML: ${e.message}');
  }
  final warnings = <String>[];
  final Object? routinesNode;
  Object? newNode;
  if (root is YamlList) {
    routinesNode = root;
  } else if (root is YamlMap) {
    routinesNode = root['routines'];
    newNode = root['new_exercises'];
  } else {
    throw const FormatException('Expected a "routines:" list.');
  }
  if (routinesNode is! YamlList || routinesNode.isEmpty) {
    throw const FormatException('The file has no routines.');
  }

  final routines = <ImportRoutine>[];
  for (var i = 0; i < routinesNode.length; i++) {
    final r = routinesNode[i];
    final where = 'Routine ${i + 1}';
    if (r is! YamlMap) throw FormatException('$where is not a map.');
    final name = _str(r['name'])?.trim();
    if (name == null || name.isEmpty) {
      throw FormatException('$where has no name.');
    }
    final times = _int(r['times_per_week'], '"$name" times_per_week') ?? 1;
    final linesNode = r['lines'] ?? r['exercises'];
    if (linesNode is! YamlList || linesNode.isEmpty) {
      throw FormatException('"$name" has no lines.');
    }
    final lines = <ImportLine>[];
    for (var j = 0; j < linesNode.length; j++) {
      final l = linesNode[j];
      final at = '"$name" line ${j + 1}';
      if (l is! YamlMap) throw FormatException('$at is not a map.');
      final linked = _str(l['linked_routine'])?.trim();
      if (linked != null && linked.isNotEmpty) {
        lines.add(ImportBlockLine(linked));
        continue;
      }
      final ex = _str(l['exercise'] ?? l['name'])?.trim();
      if (ex == null || ex.isEmpty) {
        throw FormatException('$at has no exercise or linked_routine.');
      }
      final sets = _int(l['sets'], '$at sets') ?? 3;
      final rest = _int(l['rest_seconds'], '$at rest_seconds') ?? 90;
      final reps = _int(l['reps'], '$at reps');
      final secs = _int(l['seconds_per_set'] ?? l['seconds'], '$at seconds');
      final kg = _num(l['weight_kg'], '$at weight_kg');
      if (sets < 1) throw FormatException('$at needs at least 1 set.');
      if (rest < 0) throw FormatException('$at has a negative rest.');
      if (secs != null && secs < 1) {
        throw FormatException('$at needs a positive seconds_per_set.');
      }
      lines.add(
        ImportExerciseLine(
          exercise: ex,
          sets: sets,
          restSeconds: rest,
          reps: reps != null && reps > 0 ? reps : null,
          seconds: secs,
          weightKg: kg != null && kg >= 0 ? kg : null,
          note: _note(l['note'] ?? l['cue']),
        ),
      );
    }
    routines.add(ImportRoutine(name, times.clamp(1, 7), lines));
  }

  final newExercises = <ImportNewExercise>[];
  if (newNode is YamlList) {
    for (final e in newNode) {
      if (e is! YamlMap) continue;
      final name = _str(e['name'])?.trim();
      if (name == null || name.isEmpty) continue;
      List<Muscle> muscles(Object? node) {
        final out = <Muscle>[];
        if (node is! YamlList) return out;
        for (final m in node) {
          final s = '$m'.trim().toLowerCase();
          final muscle = Muscle.fromDb(s);
          if (muscle == null) {
            warnings.add('Unknown muscle "$s" on $name ignored.');
          } else if (!out.contains(muscle)) {
            out.add(muscle);
          }
        }
        return out;
      }

      newExercises.add(
        ImportNewExercise(
          name: name,
          type: _setType(_str(e['type'])),
          category: _str(e['category'])?.trim(),
          equipment: _str(e['equipment'])?.trim(),
          primary: muscles(e['primary_muscles']),
          secondary: muscles(e['secondary_muscles']),
          note: _note(e['note']),
        ),
      );
    }
  }
  return RoutineImport(routines, newExercises, warnings);
}

String? _str(Object? v) => v == null ? null : '$v';

/// A trimmed note, or null when blank.
String? _note(Object? v) {
  final s = _str(v)?.trim();
  return (s?.isEmpty ?? true) ? null : s;
}

int? _int(Object? v, String what) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is double && v == v.roundToDouble()) return v.toInt();
  final parsed = int.tryParse('$v'.trim());
  if (parsed != null) return parsed;
  throw FormatException('$what should be a whole number, not "$v".');
}

double? _num(Object? v, String what) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  final parsed = double.tryParse('$v'.trim().replaceAll(',', '.'));
  if (parsed != null) return parsed;
  throw FormatException('$what should be a number, not "$v".');
}

SetType? _setType(String? s) => switch (s?.trim().toLowerCase()) {
  'timed' || 'time' || 'seconds' || 'hold' => SetType.timed,
  'weight_and_reps' ||
  'weight_reps' ||
  'weighted' ||
  'weight' => SetType.weightReps,
  'bodyweight_reps' || 'bodyweight' || 'reps' => SetType.bodyweightReps,
  'assisted_reps' || 'assisted' => SetType.assisted,
  _ => null,
};

// ---------------------------------------------------------------------------
// Resolved against the database
// ---------------------------------------------------------------------------

/// "Pull-ups", "pullups" and "Pull Ups" all become "pullups".
String normalizeExerciseName(String name) =>
    name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

class ExerciseToCreate {
  const ExerciseToCreate({
    required this.name,
    required this.setType,
    required this.category,
    this.equipment,
    this.primary = const [],
    this.secondary = const [],
    required this.described,
  });

  final String name;
  final SetType setType;
  final String category;
  final String? equipment;
  final List<Muscle> primary;
  final List<Muscle> secondary;

  /// Whether the file listed it under new_exercises (else it was inferred).
  final bool described;
}

sealed class ResolvedLine {
  const ResolvedLine();
}

class ResolvedExerciseLine extends ResolvedLine {
  const ResolvedExerciseLine({
    required this.line,
    required this.exerciseId,
    required this.createIndex,
    required this.lineType,
    required this.exerciseType,
  });

  final ImportExerciseLine line;

  /// The existing exercise, or null when [createIndex] names one to create.
  final String? exerciseId;
  final int? createIndex;

  /// How the line is logged.
  final SetType lineType;
  final SetType exerciseType;

  bool get timed => lineType == SetType.timed;
}

class ResolvedBlockLine extends ResolvedLine {
  const ResolvedBlockLine({
    required this.name,
    this.existingRoutineId,
    this.fileRoutineIndex,
  });

  final String name;
  final int? existingRoutineId;
  final int? fileRoutineIndex;
}

class ResolvedRoutine {
  const ResolvedRoutine(
    this.name,
    this.timesPerWeek,
    this.lines, {
    this.replacesRoutineId,
    this.clashesWith,
  });

  /// The name it will be saved under (" (2)" added when kept beside an
  /// existing routine of the same name).
  final String name;
  final int timesPerWeek;
  final List<ResolvedLine> lines;

  /// The existing routine whose contents this replaces, keeping its id so
  /// history, the plan, its colour and links to it stay attached.
  final int? replacesRoutineId;

  /// The existing routine with the same name, whether replaced or kept.
  final String? clashesWith;

  int get exerciseLineCount => lines.whereType<ResolvedExerciseLine>().length;
}

class ImportPreview {
  const ImportPreview({
    required this.routines,
    required this.toCreate,
    required this.errors,
    required this.warnings,
    this.notes = const [],
  });

  final List<ResolvedRoutine> routines;
  final List<ExerciseToCreate> toCreate;

  /// Exercise notes the import writes: only for exercises without one.
  final List<NoteToSet> notes;
  final List<String> errors;
  final List<String> warnings;

  bool get canImport => errors.isEmpty;
}

/// A note the import gives an exercise (existing by id, or one it creates).
class NoteToSet {
  const NoteToSet({
    required this.exerciseName,
    required this.text,
    this.exerciseId,
    this.createIndex,
  });

  final String exerciseName;
  final String text;
  final String? exerciseId;
  final int? createIndex;
}

/// Matches exercise names, plans the exercises to create, renames clashing
/// routines and checks linked routines against the current rules.
ImportPreview resolveImport(
  RoutineImport file, {
  required List<Exercise> exercises,
  required List<RoutineWithItems> routines,
  Set<String> keepBoth = const {},
}) {
  final errors = <String>[];
  final warnings = [...file.warnings];

  // Existing exercises by normalized name; non-archived win over archived.
  final byName = <String, Exercise>{};
  for (final e in exercises) {
    final key = normalizeExerciseName(e.name);
    final had = byName[key];
    if (had == null || (had.archived && !e.archived)) byName[key] = e;
  }
  final described = {
    for (final n in file.newExercises) normalizeExerciseName(n.name): n,
  };

  final toCreate = <ExerciseToCreate>[];
  final createIndex = <String, int>{};
  int planCreate(String key, ImportExerciseLine first) =>
      createIndex[key] ??= () {
        final d = described[key];
        final inferred = first.seconds != null
            ? SetType.timed
            : first.weightKg != null
            ? SetType.weightReps
            : SetType.bodyweightReps;
        toCreate.add(
          ExerciseToCreate(
            name: d?.name ?? first.exercise,
            setType: d?.type ?? inferred,
            category: (d?.category?.isNotEmpty ?? false)
                ? d!.category!
                : 'strength',
            equipment: d?.equipment,
            primary: d?.primary ?? const [],
            secondary: d?.secondary ?? const [],
            described: d != null,
          ),
        );
        return toCreate.length - 1;
      }();

  final fileIndex = <String, int>{};
  for (var i = 0; i < file.routines.length; i++) {
    fileIndex.putIfAbsent(file.routines[i].name.toLowerCase(), () => i);
  }
  final existing = <String, RoutineWithItems>{
    for (final r in routines) r.routine.name.toLowerCase(): r,
  };
  bool fileHasBlocks(int i) =>
      file.routines[i].lines.any((l) => l is ImportBlockLine);

  // The first file routine with an existing routine's name replaces it,
  // unless the owner chose to keep both.
  final replaces = <int, RoutineWithItems>{};
  for (final e in fileIndex.entries) {
    final ex = existing[e.key];
    if (ex != null && !keepBoth.contains(e.key)) replaces[e.value] = ex;
  }
  final replacedIds = {for (final r in replaces.values) r.routine.id};

  final taken = {
    for (final r in routines)
      if (!replacedIds.contains(r.routine.id)) r.routine.name.toLowerCase(),
  };
  String uniqueName(String name) {
    var candidate = name;
    for (var n = 2; taken.contains(candidate.toLowerCase()); n++) {
      candidate = '$name ($n)';
    }
    taken.add(candidate.toLowerCase());
    return candidate;
  }

  final out = <ResolvedRoutine>[];
  for (var i = 0; i < file.routines.length; i++) {
    final r = file.routines[i];
    final lines = <ResolvedLine>[];
    final linked = <String>{};
    for (final l in r.lines) {
      switch (l) {
        case ImportExerciseLine():
          final key = normalizeExerciseName(l.exercise);
          final match = byName[key];
          final int? ci = match == null ? planCreate(key, l) : null;
          final exType = match?.setType ?? toCreate[ci!].setType;
          final SetType lineType;
          if (l.seconds != null) {
            lineType = SetType.timed;
          } else if (l.reps != null || l.weightKg != null) {
            lineType = exType == SetType.timed ? repsTypeFor(exType) : exType;
          } else {
            lineType = exType;
          }
          lines.add(
            ResolvedExerciseLine(
              line: l,
              exerciseId: match?.id,
              createIndex: ci,
              lineType: lineType,
              exerciseType: exType,
            ),
          );
        case ImportBlockLine(:final routine):
          final key = routine.toLowerCase();
          final at = '"${r.name}" links "$routine"';
          if (!linked.add(key)) {
            errors.add('$at twice.');
            continue;
          }
          final fi = fileIndex[key];
          if (fi == i) {
            errors.add('"${r.name}" links itself.');
          } else if (fi != null) {
            if (fileHasBlocks(fi)) {
              errors.add('$at, which links other routines itself.');
            }
            lines.add(ResolvedBlockLine(name: routine, fileRoutineIndex: fi));
          } else if (existing[key] case final ex?) {
            if (ex.blocks.isNotEmpty) {
              errors.add('$at, which links other routines itself.');
            }
            lines.add(
              ResolvedBlockLine(
                name: ex.routine.name,
                existingRoutineId: ex.routine.id,
              ),
            );
          } else {
            errors.add('$at, which is not in the file or the app.');
          }
      }
    }
    final replaced = replaces[i];
    if (replaced != null && fileHasBlocks(i)) {
      // Routines that keep linking it (they are not being replaced too).
      for (final p in routines) {
        if (replacedIds.contains(p.routine.id)) continue;
        if (p.blocks.any((b) => b.$2.routine.id == replaced.routine.id)) {
          errors.add(
            '"${r.name}" is used inside "${p.routine.name}", '
            'so it cannot link other routines.',
          );
        }
      }
    }
    // Only the first file routine of a name can replace, so only it asks.
    final key = r.name.toLowerCase();
    final clash = fileIndex[key] == i ? existing[key] : null;
    // A replacing routine keeps its name; later duplicates must avoid it.
    if (replaced != null) taken.add(r.name.toLowerCase());
    out.add(
      ResolvedRoutine(
        replaced != null ? r.name : uniqueName(r.name),
        r.timesPerWeek,
        lines,
        replacesRoutineId: replaced?.routine.id,
        clashesWith: clash?.routine.name,
      ),
    );
  }

  // One note per exercise: a new exercise's own description first, then
  // the first line that carries one. Notes the owner wrote are never
  // replaced.
  final notes = <NoteToSet>[];
  final noted = <String>{};
  for (final (i, e) in toCreate.indexed) {
    final text = described[normalizeExerciseName(e.name)]?.note;
    if (text != null && noted.add('new:$i')) {
      notes.add(NoteToSet(exerciseName: e.name, text: text, createIndex: i));
    }
  }
  final byId = {for (final e in exercises) e.id: e};
  for (final r in out) {
    for (final l in r.lines.whereType<ResolvedExerciseLine>()) {
      final text = l.line.note;
      if (text == null) continue;
      if (l.exerciseId case final id?) {
        final e = byId[id]!;
        if (e.note != null || !noted.add('id:$id')) continue;
        notes.add(NoteToSet(exerciseName: e.name, text: text, exerciseId: id));
      } else if (noted.add('new:${l.createIndex}')) {
        notes.add(
          NoteToSet(
            exerciseName: toCreate[l.createIndex!].name,
            text: text,
            createIndex: l.createIndex,
          ),
        );
      }
    }
  }

  return ImportPreview(
    routines: out,
    toCreate: toCreate,
    notes: notes,
    errors: errors,
    warnings: warnings,
  );
}

/// The set-type override stored on the line (null = the exercise's own).
SetType? lineTypeOverride(ResolvedExerciseLine l) =>
    lineTypeToStore(l.lineType, l.exerciseType);

// ---------------------------------------------------------------------------
// Instructions for Claude
// ---------------------------------------------------------------------------

/// The prompt that teaches Claude the file format. [exerciseNames] are all
/// exercises in the app, so Claude can use the exact names.
String claudeInstructions(
  List<String> exerciseNames, {
  List<String> routineNames = const [],
}) =>
    '''
You are helping me plan workouts for my training app, Record to Fit.
When I ask for routines, reply with ONE YAML file in the format below and,
if you have Google Drive access, save it to my Drive as "routines.yaml"
(overwrite an older one). I import that file in the app.

Format:
```yaml
routines:
  - name: Pre-workout mobility        # unique name
    times_per_week: 3                 # 1-7
    lines:
      - {exercise: Arm Circles, sets: 1, seconds_per_set: 30, rest_seconds: 10}
      - {exercise: Bodyweight Walking Lunge, sets: 1, reps: 10, rest_seconds: 10}
  - name: Home full body
    times_per_week: 3
    lines:
      - linked_routine: Pre-workout mobility   # runs that routine here
      - {exercise: Pullups, sets: 4, reps: 8, rest_seconds: 150,
         note: "Full hang at the bottom, chest to the bar"}
      - {exercise: Goblet Squat, sets: 4, reps: 12, weight_kg: 16, rest_seconds: 90}
      - {exercise: Parallette L-Sit, sets: 3, seconds_per_set: 20, rest_seconds: 60}
new_exercises:                        # only exercises NOT in the list below
  - name: Parallette L-Sit
    type: timed                       # timed | weight_and_reps | bodyweight_reps | assisted_reps
    category: strength                # strength | stretching | cardio | plyometrics
    equipment: other
    primary_muscles: [abdominals]
    secondary_muscles: [triceps, quadriceps]
    note: Hands on the parallettes, shoulders down, legs locked
```

Rules:
- Use the exact exercise names from the list below whenever one fits.
  Anything else goes under new_exercises.
- Each line has reps OR seconds_per_set. Weights are kg, times seconds.
- An optional note on a line or a new exercise is a short form cue (one
  sentence). It becomes that exercise's note in the app, shown during
  workouts, unless I already wrote one.
- The app has no left/right sides: for one-sided work use 2 sets (one per
  side) or say "per side" in the routine name.
- A linked routine must not link other routines itself. Use it for
  warm-ups and cool-downs shared between routines.
- Muscles: abdominals, abductors, adductors, biceps, calves, chest,
  forearms, glutes, hamstrings, lats, lower back, middle back, neck,
  quadriceps, shoulders, traps, triceps.
- My training history may be attached as a YAML export from the same app;
  use it to pick sensible weights and reps.
- A routine with the same name as one of my routines REPLACES it in the
  app. To change a routine, reuse its exact name and write all its lines.
  For a new routine, pick a name that is not taken.

My routines: ${routineNames.isEmpty ? '(none yet)' : routineNames.join('; ')}

Exercises in the app:
${exerciseNames.join('; ')}
''';
