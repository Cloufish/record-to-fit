import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/ui/progress/progress_prefs.dart';
import 'package:record_to_fit/ui/workout/workout_providers.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/domain/units.dart';
import 'package:record_to_fit/ui/library/exercise_progress_chart.dart';

WorkoutSet _set(int id, DateTime at, int seconds) => WorkoutSet(
  id: id,
  workoutId: id,
  exerciseId: 'row',
  exerciseOrder: 0,
  setIndex: 0,
  setType: SetType.timed,
  isWarmup: false,
  seconds: seconds,
  completedAt: at,
);

void main() {
  testWidgets('timed chart is titled "Longest time" with m:ss tick labels', (
    tester,
  ) async {
    final sessions = [
      (DateTime(2026, 11, 1), [_set(1, DateTime(2026, 11, 1), 60)]),
      (DateTime(2026, 11, 8), [_set(2, DateTime(2026, 11, 8), 600)]),
    ];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          exerciseSessionsProvider.overrideWith(
            (ref, id) => Stream.value(sessions),
          ),
          weightUnitProvider.overrideWith((ref) => Stream.value(WeightUnit.kg)),
          exerciseChartRangeProvider.overrideWith(
            (ref) => Stream.value(OverviewPeriod.all),
          ),
          workoutClockProvider.overrideWithValue(() => DateTime(2026, 11, 29)),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: ExerciseProgressChart(
              exerciseId: 'row',
              setType: SetType.timed,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Longest time'), findsOneWidget);
    expect(find.text('Longest hold (s)'), findsNothing);
    expect(find.text('10:00'), findsOneWidget);
  });
}
