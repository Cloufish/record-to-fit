import '../data/db.dart';
import 'set_type.dart';

/// The type a routine line is logged as: its own override, else the
/// exercise's.
SetType effectiveLineType(RoutineExercise line, Exercise exercise) =>
    line.setType ?? exercise.setType;

/// What "Reps" means for an exercise: its own type when that is rep-based,
/// bodyweightReps when the exercise itself is timed.
SetType repsTypeFor(SetType exerciseType) =>
    exerciseType == SetType.timed ? SetType.bodyweightReps : exerciseType;

/// The value to store on a routine line for a chosen [type]: null when it is
/// just the exercise's own type, so the line keeps following the exercise.
SetType? lineTypeToStore(SetType type, SetType exerciseType) =>
    type == exerciseType ? null : type;
