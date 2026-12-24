import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/domain/units.dart';
import 'package:record_to_fit/ui/library/exercise_progress_chart.dart';
import 'package:record_to_fit/ui/library/exercise_records_card.dart';
import 'package:record_to_fit/ui/workout/workout_providers.dart';

WorkoutSet _w(int id, DateTime at, double kg, int reps) => WorkoutSet(
  id: id,
  workoutId: id,
  exerciseId: 'x',
  exerciseOrder: 0,
  setIndex: 0,
  setType: SetType.weightReps,
  isWarmup: false,
  weightKg: kg,
  reps: reps,
  completedAt: at,
);

Future<void> _mount(
  WidgetTester t,
  List<(DateTime, List<WorkoutSet>)> sessions, {
  WeightUnit unit = WeightUnit.kg,
}) async {
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        exerciseSessionsProvider.overrideWith(
          (ref, id) => Stream.value(sessions),
        ),
        weightUnitProvider.overrideWith((ref) => Stream.value(unit)),
      ],
      child: const MaterialApp(
        home: Scaffold(
          body: ExerciseRecordsCard(
            exerciseId: 'x',
            setType: SetType.weightReps,
          ),
        ),
      ),
    ),
  );
  await t.pump();
  await t.pump();
}

void main() {
  testWidgets('lists records in the user unit with dates', (t) async {
    await _mount(t, [
      (DateTime(2026, 3, 5), [_w(1, DateTime(2026, 3, 5), 100, 1)]),
    ], unit: WeightUnit.lb);
    expect(find.text('Records'), findsOneWidget);
    expect(find.text('Heaviest weight'), findsOneWidget);
    expect(find.text('220.5 lb × 1'), findsWidgets);
    expect(find.textContaining('5 Mar 2026'), findsWidgets);
  });

  testWidgets('hidden without records', (t) async {
    await _mount(t, const []);
    expect(find.text('Records'), findsNothing);
  });
}
