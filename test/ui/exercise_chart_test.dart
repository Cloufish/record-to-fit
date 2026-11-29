import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/domain/units.dart';
import 'package:record_to_fit/ui/library/exercise_progress_chart.dart';
import 'package:record_to_fit/ui/workout/workout_providers.dart';

final _now = DateTime(2026, 11, 29, 12);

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

late AppDatabase db;

Future<void> _mount(
  WidgetTester t,
  List<(DateTime, List<WorkoutSet>)> sessions, {
  SetType type = SetType.weightReps,
}) async {
  t.view.physicalSize = const Size(800, 1600);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        appDocsDirProvider.overrideWithValue(Directory.systemTemp),
        workoutClockProvider.overrideWithValue(() => _now),
        exerciseSessionsProvider.overrideWith(
          (ref, id) => Stream.value(sessions),
        ),
        weightUnitProvider.overrideWith((ref) => Stream.value(WeightUnit.kg)),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ExerciseProgressChart(exerciseId: 'x', setType: type),
          ),
        ),
      ),
    ),
  );
  await _settle(t);
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 4; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await t.pump();
  }
}

Future<void> _teardown(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(milliseconds: 1));
  await t.runAsync(db.close);
}

LineChartData _line(WidgetTester t) =>
    t.widget<LineChart>(find.byType(LineChart)).data;

DateTime _ago(int days) => _now.subtract(Duration(days: days));

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUp(() => db = AppDatabase.forTesting());

  final rising = [
    (_ago(30), [_w(1, _ago(30), 60, 5)]),
    (_ago(20), [_w(2, _ago(20), 70, 5)]),
    (_ago(10), [_w(3, _ago(10), 65, 5)]),
    (_ago(1), [_w(4, _ago(1), 80, 5)]),
  ];

  testWidgets('weight exercises show four metric buttons', (t) async {
    await _mount(t, rising);
    for (final l in [
      'Heaviest weight',
      'One rep max',
      'Best volume',
      '# of reps',
    ]) {
      expect(find.text(l), findsOneWidget);
    }
    await _teardown(t);
  });

  testWidgets('timed exercises hide the weight metrics', (t) async {
    await _mount(t, const [], type: SetType.timed);
    expect(find.text('Longest time'), findsOneWidget);
    expect(find.text('Total time'), findsOneWidget);
    expect(find.text('Heaviest weight'), findsNothing);
    await _teardown(t);
  });

  testWidgets('switching metric redraws the chart', (t) async {
    await _mount(t, rising);
    expect(_line(t).lineBarsData.single.spots.last.y, 80);
    await t.tap(find.text('# of reps'));
    await _settle(t);
    expect(_line(t).lineBarsData.single.spots.last.y, 5);
    await _teardown(t);
  });

  testWidgets('PR points are gold and the badge shows for a latest PR', (
    t,
  ) async {
    await _mount(t, rising);
    expect(find.text('PR'), findsOneWidget);
    final bar = _line(t).lineBarsData.single;
    Color dot(int i) => (bar.dotData.getDotPainter(
      bar.spots[i],
      0,
      bar,
      i,
    ) as FlDotCirclePainter).color;
    expect(dot(1), prGold);
    expect(dot(3), prGold);
    expect(dot(0), isNot(prGold));
    expect(dot(2), isNot(prGold));
    await _teardown(t);
  });

  testWidgets('no badge when the latest session is not a PR', (t) async {
    final flat = [
      (_ago(20), [_w(1, _ago(20), 80, 5)]),
      (_ago(1), [_w(2, _ago(1), 70, 5)]),
    ];
    await _mount(t, flat);
    expect(find.text('PR'), findsNothing);
    await _teardown(t);
  });

  testWidgets('range defaults to 3M, All widens it and is persisted', (
    t,
  ) async {
    final old = [
      (_ago(300), [_w(10, _ago(300), 40, 5)]),
      (_ago(200), [_w(11, _ago(200), 50, 5)]),
      ...rising,
    ];
    await _mount(t, old);
    expect(_line(t).lineBarsData.single.spots, hasLength(4));
    await t.tap(find.text('All'));
    await _settle(t);
    expect(_line(t).lineBarsData.single.spots, hasLength(6));
    final stored = await t.runAsync(
      () => (db.select(
        db.settings,
      )..where((s) => s.key.equals('chart.range'))).getSingle(),
    );
    expect(stored!.value, 'all');
    await _teardown(t);
  });
}
