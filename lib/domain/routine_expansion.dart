import 'dart:convert';

import '../data/db.dart';
import '../data/routine_repo.dart';
import 'routine_set_type.dart';
import 'set_type.dart';

/// One exercise of a routine once its blocks are flattened: the fields kept in
/// the workout's expansion snapshot.
class ExpandedItem {
  const ExpandedItem({
    required this.exerciseId,
    required this.targetSets,
    this.targetReps,
    this.targetSeconds,
    this.targetWeightKg,
    required this.restSeconds,
    required this.setType,
    this.group,
  });

  factory ExpandedItem.fromLine(
    RoutineExercise item,
    Exercise exercise, {
    String? group,
  }) => ExpandedItem(
    exerciseId: item.exerciseId,
    targetSets: item.targetSets,
    targetReps: item.targetReps,
    targetSeconds: item.targetSeconds,
    targetWeightKg: item.targetWeightKg,
    restSeconds: item.restSeconds,
    setType: effectiveLineType(item, exercise),
    group: group,
  );

  final String exerciseId;
  final int targetSets;
  final int? targetReps;
  final int? targetSeconds;
  final double? targetWeightKg;
  final int restSeconds;

  /// The effective type of the line (its own override, else the exercise's).
  final SetType setType;

  /// The block routine's name, or null for the routine's own lines.
  final String? group;

  Map<String, Object?> toJson() => {
    'exerciseId': exerciseId,
    'targetSets': targetSets,
    'targetReps': targetReps,
    'targetSeconds': targetSeconds,
    'targetWeightKg': targetWeightKg,
    'restSeconds': restSeconds,
    'setType': setType.name,
    'group': group,
  };

  static ExpandedItem fromJson(Map<String, Object?> j) => ExpandedItem(
    exerciseId: j['exerciseId']! as String,
    targetSets: (j['targetSets']! as num).toInt(),
    targetReps: (j['targetReps'] as num?)?.toInt(),
    targetSeconds: (j['targetSeconds'] as num?)?.toInt(),
    targetWeightKg: (j['targetWeightKg'] as num?)?.toDouble(),
    restSeconds: (j['restSeconds']! as num).toInt(),
    setType: SetType.values.byName(j['setType']! as String),
    group: j['group'] as String?,
  );

  /// A routine line carrying these targets, for prefill and target text.
  RoutineExercise toTarget(int routineId, int position) => RoutineExercise(
    id: 0,
    routineId: routineId,
    exerciseId: exerciseId,
    position: position,
    targetSets: targetSets,
    targetReps: targetReps,
    targetWeightKg: targetWeightKg,
    targetSeconds: targetSeconds,
    restSeconds: restSeconds,
    setType: setType,
  );
}

/// The routine's exercises in order, with every block replaced by the linked
/// routine's own exercises (grouped under its name).
List<ExpandedItem> expandRoutine(RoutineWithItems r) => [
  for (final line in linesOf(r))
    ...switch (line) {
      ExerciseLine(:final item, :final exercise) => [
        ExpandedItem.fromLine(item, exercise),
      ],
      BlockLine(:final linked) => [
        for (final (item, exercise) in linked.items)
          ExpandedItem.fromLine(item, exercise, group: linked.routine.name),
      ],
    },
];

String encodeExpansion(List<ExpandedItem> items) =>
    jsonEncode([for (final i in items) i.toJson()]);

/// The stored expansion, or null when [raw] is missing or malformed.
List<ExpandedItem>? decodeExpansion(String? raw) {
  if (raw == null) return null;
  try {
    return [
      for (final e in jsonDecode(raw) as List)
        ExpandedItem.fromJson((e as Map).cast<String, Object?>()),
    ];
  } catch (_) {
    return null;
  }
}
