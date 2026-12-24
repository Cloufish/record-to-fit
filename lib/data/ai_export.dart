import 'package:drift/drift.dart';

import '../domain/routine_set_type.dart';
import '../domain/set_type.dart';
import '../domain/yaml_writer.dart';
import 'db.dart';
import 'plan_repo.dart';
import 'routine_repo.dart';

const _weekdays = [
  'monday',
  'tuesday',
  'wednesday',
  'thursday',
  'friday',
  'saturday',
  'sunday',
];

String _two(int n) => n.toString().padLeft(2, '0');
String _date(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';
String _dateTime(DateTime d) => '${_date(d)} ${_two(d.hour)}:${_two(d.minute)}';

String _type(SetType t) => switch (t) {
  SetType.weightReps => 'weight_and_reps',
  SetType.bodyweightReps => 'bodyweight_reps',
  SetType.assisted => 'assisted_reps',
  SetType.timed => 'timed',
};

/// The training data as YAML for an AI assistant to analyse: routines, the
/// weekly plan, every workout with its sets, body measurements and the
/// exercises they use. Weights are always kg, durations seconds.
Future<String> buildAiExport(AppDatabase db, {required DateTime now}) async {
  final routines = await RoutineRepo(db).watchAll().first;
  final pattern = await PlanRepo(db, () => now).currentPattern();
  final workouts = await (db.select(
    db.workouts,
  )..orderBy([(w) => OrderingTerm.asc(w.startedAt)])).get();
  final sets =
      await (db.select(db.workoutSets)..orderBy([
            (s) => OrderingTerm.asc(s.workoutId),
            (s) => OrderingTerm.asc(s.exerciseOrder),
            (s) => OrderingTerm.asc(s.setIndex),
          ]))
          .get();
  final allExercises = {
    for (final e in await db.select(db.exercises).get()) e.id: e,
  };

  final usedIds = <String>{
    for (final s in sets) s.exerciseId,
    for (final r in routines)
      for (final (item, _) in r.items) item.exerciseId,
    for (final e in allExercises.values)
      if (e.isCustom) e.id,
  };
  String name(String id) => allExercises[id]?.name ?? id;

  final routineNames = {for (final r in routines) r.routine.id: r.routine.name};

  final setsByWorkout = <int, List<WorkoutSet>>{};
  for (final s in sets) {
    (setsByWorkout[s.workoutId] ??= []).add(s);
  }

  final finished = workouts.where((w) => w.finishedAt != null).toList();

  final types = await (db.select(
    db.measurementTypes,
  )..orderBy([(t) => OrderingTerm.asc(t.sortOrder)])).get();
  final measurements = await (db.select(
    db.measurements,
  )..orderBy([(m) => OrderingTerm.asc(m.takenAt)])).get();

  final doc = <String, Object?>{
    'about':
        'Strength training log exported from the Record to Fit app for '
        'analysis. Weights are in kg, durations and rest in seconds. RPE is '
        'rate of perceived exertion (6-10). Warm-up sets are marked.',
    'exported_at': _dateTime(now),
    'summary': {
      'finished_workouts': finished.length,
      'first_workout': finished.isEmpty
          ? null
          : _date(finished.first.startedAt),
      'last_workout': finished.isEmpty ? null : _date(finished.last.startedAt),
      'routines': routines.length,
    },
    'routines': [
      for (final r in routines)
        {
          'name': r.routine.name,
          'times_per_week': r.routine.timesPerWeek,
          'lines': [
            for (final line in linesOf(r))
              switch (line) {
                ExerciseLine(:final item, :final exercise) => _routineLine(
                  item,
                  exercise,
                ),
                BlockLine(:final linked) => {
                  'linked_routine': linked.routine.name,
                },
              },
          ],
        },
    ],
    'weekly_plan': {
      for (final e in pattern.entries)
        _weekdays[e.key - 1]: !e.value.planned
            ? 'rest'
            : (routineNames[e.value.routineId] ?? 'any routine'),
    },
    'workouts': [
      for (final w in finished)
        {
          'date': _date(w.startedAt),
          'started': _dateTime(w.startedAt),
          'duration_minutes': w.finishedAt!.difference(w.startedAt).inMinutes,
          'routine': w.routineName,
          'note': (w.note?.trim().isEmpty ?? true) ? null : w.note!.trim(),
          'exercises': _workoutExercises(setsByWorkout[w.id] ?? const [], name),
        },
    ],
    'body_measurements': [
      for (final t in types)
        if (measurements.any((m) => m.typeId == t.id))
          {
            'name': t.name,
            'unit': t.unit,
            'entries': [
              for (final m in measurements)
                if (m.typeId == t.id)
                  YamlFlow({'date': _date(m.takenAt), 'value': m.value}),
            ],
          },
    ],
    'exercises': [
      for (final id
          in usedIds.toList()..sort((a, b) => name(a).compareTo(name(b))))
        if (allExercises[id] case final e?)
          {
            'name': e.name,
            'type': _type(e.setType),
            'category': e.category,
            'equipment': e.equipment,
            'level': e.level,
            'primary_muscles': e.primaryMuscles,
            'secondary_muscles': e.secondaryMuscles,
            'custom': e.isCustom ? true : null,
            'note': e.note,
          },
    ],
  };
  return '# Record to Fit training export\n${toYaml(doc)}';
}

Map<String, Object?> _routineLine(RoutineExercise item, Exercise exercise) {
  final timed = effectiveLineType(item, exercise) == SetType.timed;
  return {
    'exercise': exercise.name,
    'sets': item.targetSets,
    'reps': timed ? null : item.targetReps,
    'seconds_per_set': timed ? (item.targetSeconds ?? 30) : null,
    'weight_kg': timed ? null : item.targetWeightKg,
    'rest_seconds': item.restSeconds,
  };
}

List<Map<String, Object?>> _workoutExercises(
  List<WorkoutSet> sets,
  String Function(String id) name,
) {
  final out = <Map<String, Object?>>[];
  for (final s in sets) {
    if (out.isEmpty || out.last['_order'] != s.exerciseOrder) {
      out.add({
        '_order': s.exerciseOrder,
        'name': name(s.exerciseId),
        'sets': [],
      });
    }
    (out.last['sets']! as List).add(
      YamlFlow({
        'warmup': s.isWarmup ? true : null,
        'weight_kg': s.weightKg,
        'reps': s.reps,
        'seconds': s.seconds,
        'rpe': s.rpe,
      }),
    );
  }
  return [
    for (final m in out)
      {
        for (final e in m.entries)
          if (e.key != '_order') e.key: e.value,
      },
  ];
}
