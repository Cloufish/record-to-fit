import 'package:drift/drift.dart' show Value;

import '../data/db.dart';
import 'routine_set_type.dart';
import 'set_type.dart';

/// Values to set on several routine lines at once; null means keep.
class BatchEdit {
  const BatchEdit({
    this.sets,
    this.reps,
    this.seconds,
    this.weightKg,
    this.restSeconds,
  });

  final int? sets;
  final int? reps;
  final int? seconds;
  final double? weightKg;
  final int? restSeconds;

  bool get isEmpty =>
      sets == null &&
      reps == null &&
      seconds == null &&
      weightKg == null &&
      restSeconds == null;
}

bool _isTimed(SetType t) => t == SetType.timed;
bool _isWeighted(SetType t) =>
    t == SetType.weightReps || t == SetType.assisted;

/// How many of [lines] each type-specific field applies to.
({int reps, int seconds, int weight}) batchApplicability(
  List<(RoutineExercise, Exercise)> lines,
) {
  var reps = 0, seconds = 0, weight = 0;
  for (final (item, exercise) in lines) {
    final t = effectiveLineType(item, exercise);
    if (_isTimed(t)) {
      seconds++;
    } else {
      reps++;
    }
    if (_isWeighted(t)) weight++;
  }
  return (reps: reps, seconds: seconds, weight: weight);
}

/// One companion per line that [edit] changes. Reps go only to rep lines,
/// the duration only to timed lines and the weight only to weighted lines;
/// sets and rest go to every line.
List<RoutineExercisesCompanion> batchEditCompanions(
  List<(RoutineExercise, Exercise)> lines,
  BatchEdit edit,
) {
  final out = <RoutineExercisesCompanion>[];
  for (final (item, exercise) in lines) {
    final t = effectiveLineType(item, exercise);
    final reps = !_isTimed(t) ? edit.reps : null;
    final seconds = _isTimed(t) ? edit.seconds : null;
    final weight = _isWeighted(t) ? edit.weightKg : null;
    if (edit.sets == null &&
        edit.restSeconds == null &&
        reps == null &&
        seconds == null &&
        weight == null) {
      continue;
    }
    Value<T> opt<T>(T? v) => v == null ? Value<T>.absent() : Value<T>(v);
    out.add(
      RoutineExercisesCompanion(
        id: Value(item.id),
        targetSets: opt(edit.sets),
        restSeconds: opt(edit.restSeconds),
        targetReps: opt(reps),
        targetSeconds: opt(seconds),
        targetWeightKg: opt(weight),
      ),
    );
  }
  return out;
}
