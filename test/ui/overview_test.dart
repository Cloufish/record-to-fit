import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, TapUpDetails;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/domain/muscles.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/domain/units.dart';
import 'package:record_to_fit/ui/common/body_map.dart';
import 'package:record_to_fit/ui/progress/muscle_volume_screen.dart';
import 'package:record_to_fit/ui/progress/overview_screen.dart';
import 'package:record_to_fit/ui/progress/progress_tab.dart';

// Thursday of the week starting Monday 2026-11-23.
final _now = DateTime(2026, 11, 26, 12);

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 5; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await t.pump();
  }
}

Future<void> _ex(
  AppDatabase db,
  String id,
  List<String> primary,
  List<String> secondary,
) => db
    .into(db.exercises)
    .insert(
      ExercisesCompanion.insert(
        id: id,
        name: id,
        category: 'strength',
        primaryMuscles: primary,
        secondaryMuscles: secondary,
        instructions: const [],
        images: const [],
        setType: SetType.weightReps,
        isCustom: false,
      ),
    );

Future<void> _workout(
  AppDatabase db,
  DateTime start,
  Duration length,
  String exercise,
  List<(double, int)> sets,
) async {
  final w = await db
      .into(db.workouts)
      .insert(
        WorkoutsCompanion.insert(
          startedAt: start,
          finishedAt: Value(start.add(length)),
        ),
      );
  for (var i = 0; i < sets.length; i++) {
    await db
        .into(db.workoutSets)
        .insert(
          WorkoutSetsCompanion.insert(
            workoutId: w,
            exerciseId: exercise,
            exerciseOrder: 0,
            setIndex: i,
            setType: SetType.weightReps,
            weightKg: Value(sets[i].$1),
            reps: Value(sets[i].$2),
            completedAt: start.add(Duration(minutes: 5 + i)),
          ),
        );
  }
}

Future<AppDatabase> _seed() async {
  final db = AppDatabase.forTesting();
  await _ex(db, 'Bench', ['chest'], ['triceps']);
  await _ex(db, 'Squat', ['quadriceps'], ['glutes']);
  // This week: bench 2 x 100 kg x 10 (1 h), squat 1 x 50 kg x 10.
  await _workout(
    db,
    DateTime(2026, 11, 23, 9),
    const Duration(hours: 1),
    'Bench',
    [(100, 10), (100, 10)],
  );
  await _workout(
    db,
    DateTime(2026, 11, 25, 9),
    const Duration(minutes: 30),
    'Squat',
    [(50, 10)],
  );
  // Last week (Mon 16th): bench 1 x 60 x 10.
  await _workout(
    db,
    DateTime(2026, 11, 17, 9),
    const Duration(minutes: 45),
    'Bench',
    [(60, 10)],
  );
  return db;
}

Future<AppDatabase> _pump(
  WidgetTester t,
  Widget home, {
  WeightUnit unit = WeightUnit.kg,
  Future<void> Function(AppDatabase)? extraSeed,
}) async {
  t.view.physicalSize = const Size(800, 2400);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  final db = await t.runAsync(_seed) as AppDatabase;
  await t.runAsync(() => SettingsRepo(db).setWeightUnit(unit));
  if (extraSeed != null) await t.runAsync(() => extraSeed(db));
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        workoutClockProvider.overrideWithValue(() => _now),
      ],
      child: MaterialApp(home: home),
    ),
  );
  await _settle(t);
  addTearDown(() async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  });
  return db;
}

List<BarChartRodData> _rods(WidgetTester t) => [
  for (final g in t.widget<BarChart>(find.byType(BarChart)).data.barGroups)
    g.barRods.single,
];

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('Overview', () {
    testWidgets('weekly volume bars, current week highlighted, header', (
      t,
    ) async {
      await _pump(t, const OverviewScreen());
      final rods = _rods(t);
      expect(rods.length, 13); // 3M default
      expect(rods.last.toY, 2500);
      expect(rods[rods.length - 2].toY, 600);
      expect(rods.last.color, isNot(rods.first.color));
      expect(find.text('2 500 kg'), findsOneWidget);
      expect(find.text('This week'), findsWidgets);
    });

    testWidgets('metric toggle switches to duration and workouts', (t) async {
      await _pump(t, const OverviewScreen());
      await t.tap(find.text('Duration'));
      await _settle(t);
      expect(_rods(t).last.toY, 90); // minutes
      expect(find.text('1:30'), findsOneWidget);
      await t.tap(find.text('Workouts'));
      await _settle(t);
      expect(_rods(t).last.toY, 2);
      expect(find.text('2'), findsWidgets);
    });

    testWidgets('period toggle changes the number of weeks; All trims', (
      t,
    ) async {
      await _pump(t, const OverviewScreen());
      await t.tap(find.text('6M'));
      await _settle(t);
      expect(_rods(t).length, 26);
      await t.tap(find.text('Year'));
      await _settle(t);
      expect(_rods(t).length, 52);
      await t.tap(find.text('All'));
      await _settle(t);
      expect(_rods(t).length, 2); // first trained week .. this week
    });

    testWidgets('volume is shown in the user unit', (t) async {
      await _pump(t, const OverviewScreen(), unit: WeightUnit.lb);
      expect(find.text(formatVolume(2500, WeightUnit.lb)), findsOneWidget);
      expect(find.text('5 512 lb'), findsOneWidget);
      expect(_rods(t).last.toY, closeTo(5511.55, 0.01));
    });

    testWidgets('body map front and back shaded by this week', (t) async {
      await _pump(t, const OverviewScreen());
      final maps = t.widgetList<BodyMap>(find.byType(BodyMap)).toList();
      expect(maps.map((m) => m.side), [BodySide.front, BodySide.back]);
      expect(maps.first.intensity[Muscle.chest], 1);
      expect(maps.first.intensity[Muscle.quadriceps], 0.25);
      expect(maps.first.intensity[Muscle.triceps], 0.5);
      expect(maps.first.intensity.values.every((v) => v >= 0 && v <= 1), true);
    });

    testWidgets('tapping the body map opens the muscle volume list', (t) async {
      await _pump(t, const OverviewScreen());
      await t.tap(find.byType(BodyMap).first);
      await _settle(t);
      expect(find.byType(MuscleVolumeScreen), findsOneWidget);
    });

    testWidgets('empty history does not produce NaN intensity', (t) async {
      t.view.physicalSize = const Size(800, 2400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final db = AppDatabase.forTesting();
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            workoutClockProvider.overrideWithValue(() => _now),
          ],
          child: const MaterialApp(home: OverviewScreen()),
        ),
      );
      await _settle(t);
      expect(
        t.widgetList<BodyMap>(find.byType(BodyMap)).first.intensity,
        isEmpty,
      );
      expect(find.text('0 kg'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(milliseconds: 1));
      await t.runAsync(db.close);
    });
  });

  group('Overview past week', () {
    Future<void> tapBar(WidgetTester t, int i) async {
      final data = t.widget<BarChart>(find.byType(BarChart)).data;
      final group = data.barGroups[i];
      data.barTouchData.touchCallback!(
        FlTapUpEvent(TapUpDetails(kind: PointerDeviceKind.touch)),
        BarTouchResponse(
          touchLocation: Offset.zero,
          touchChartCoordinate: Offset.zero,
          spot: BarTouchedSpot(
            group,
            i,
            group.barRods.single,
            0,
            null,
            -1,
            FlSpot(i.toDouble(), group.barRods.single.toY),
            Offset.zero,
          ),
        ),
      );
      await _settle(t);
    }

    testWidgets('tapping last week shows its numbers, heading and chip', (
      t,
    ) async {
      await _pump(t, const OverviewScreen());
      await tapBar(t, 11);
      expect(find.text('Week of 16/11'), findsOneWidget);
      expect(find.text('Week of 16/11 by muscle'), findsOneWidget);
      expect(find.text('600 kg'), findsOneWidget);
      expect(find.text('Back to this week'), findsOneWidget);
      final maps = t.widgetList<BodyMap>(find.byType(BodyMap)).toList();
      expect(maps.first.intensity[Muscle.chest], 1);
      expect(maps.first.intensity.containsKey(Muscle.quadriceps), false);
      final rods = _rods(t);
      final primary = Theme.of(t.element(find.byType(BarChart)))
          .colorScheme
          .primary;
      expect(rods[11].color, primary);
      expect(rods[12].color, isNot(primary));
      expect(rods[12].borderSide.width, greaterThan(0));
      // the chart itself keeps every week
      expect(rods.length, 13);
      expect(rods.last.toY, 2500);
    });

    testWidgets('the chip returns to this week', (t) async {
      await _pump(t, const OverviewScreen());
      await tapBar(t, 11);
      await t.tap(find.text('Back to this week'));
      await _settle(t);
      expect(find.text('Back to this week'), findsNothing);
      expect(find.text('2 500 kg'), findsOneWidget);
      expect(find.text('This week by muscle'), findsOneWidget);
    });

    testWidgets('All keeps a selected empty week instead of trimming it', (
      t,
    ) async {
      await _pump(t, const OverviewScreen());
      await t.tap(find.text('6M'));
      await _settle(t);
      await tapBar(t, 0);
      final label = find.textContaining('Week of ').evaluate().first;
      final heading = (label.widget as Text).data!;
      await t.tap(find.text('All'));
      await _settle(t);
      expect(t.takeException(), isNull);
      expect(find.text(heading), findsOneWidget);
      expect(find.text('0 kg'), findsOneWidget);
      final primary = Theme.of(t.element(find.byType(BarChart)))
          .colorScheme
          .primary;
      expect(_rods(t).first.color, primary);
    });

    testWidgets('range change that excludes the week resets it', (t) async {
      await _pump(t, const OverviewScreen());
      await t.tap(find.text('6M'));
      await _settle(t);
      await tapBar(t, 0);
      expect(find.text('Back to this week'), findsOneWidget);
      await t.tap(find.text('3M'));
      await _settle(t);
      expect(t.takeException(), isNull);
      expect(find.text('Back to this week'), findsNothing);
      expect(find.text('2 500 kg'), findsOneWidget);
    });

    testWidgets('muscle volume opened from a past week shows that week', (
      t,
    ) async {
      await _pump(t, const OverviewScreen());
      await tapBar(t, 11);
      await t.tap(find.byType(BodyMap).first);
      await _settle(t);
      expect(find.byType(MuscleVolumeScreen), findsOneWidget);
      expect(find.text('600 kg'), findsWidgets);
      expect(find.text('2 000 kg'), findsNothing);
      expect(find.text('Last 4 weeks'), findsNothing);
    });
  });
  group('Muscle volume', () {
    testWidgets('rows sorted by kg then sets, bars scaled to the top', (
      t,
    ) async {
      await _pump(t, const MuscleVolumeScreen());
      final order = [
        for (final e in t.widgetList(
          find.byWidgetPredicate(
            (w) => w.key is ValueKey && '${w.key}'.contains('muscle-row-'),
          ),
        ))
          RegExp(r'muscle-row-\w+').firstMatch('${e.key}')!.group(0)!,
      ].toSet().toList();
      // chest 2000, quads 500, triceps 1000 (secondary half), glutes 250.
      expect(order, [
        'muscle-row-chest',
        'muscle-row-triceps',
        'muscle-row-quadriceps',
        'muscle-row-glutes',
      ]);
      double bar(String k) => t
          .widget<LinearProgressIndicator>(find.byKey(Key('kg-bar-$k')))
          .value!;
      expect(bar('chest'), 1);
      expect(bar('triceps'), 0.5);
      expect(bar('glutes'), 0.125);
      expect(
        t
            .widget<LinearProgressIndicator>(
              find.byKey(const Key('sets-bar-chest')),
            )
            .value,
        1,
      );
      expect(find.text('2 000 kg'), findsOneWidget);
      // each row shows a mini figure with its muscle highlighted
      final mini = t.widget<BodyMap>(
        find.descendant(
          of: find.byKey(const Key('muscle-row-chest')),
          matching: find.byType(BodyMap),
        ),
      );
      expect(mini.highlight, Muscle.chest);
      expect(mini.side, BodySide.front);
    });

    testWidgets('period Last 4 weeks includes last week', (t) async {
      await _pump(t, const MuscleVolumeScreen());
      await t.tap(find.text('Last 4 weeks'));
      await _settle(t);
      expect(find.text('2 600 kg'), findsOneWidget); // chest 2000 + 600
    });

    testWidgets('kg shown in lb', (t) async {
      await _pump(t, const MuscleVolumeScreen(), unit: WeightUnit.lb);
      expect(find.text('4 409 lb'), findsOneWidget);
    });

    testWidgets('tap a row lists contributing exercises', (t) async {
      await _pump(t, const MuscleVolumeScreen());
      await t.tap(find.byKey(const Key('muscle-row-glutes')));
      await _settle(t);
      expect(find.text('Squat'), findsOneWidget);
      expect(find.textContaining('250 kg'), findsWidgets);
      expect(find.textContaining('0.5 sets'), findsWidgets);
    });
  });

  testWidgets('workouts axis uses whole-number ticks', (t) async {
    await _pump(t, const OverviewScreen());
    await t.tap(find.text('Workouts'));
    await _settle(t);
    final chart = t.widget<BarChart>(find.byType(BarChart)).data;
    final interval = chart.titlesData.leftTitles.sideTitles.interval;
    expect(interval, isNotNull);
    expect(interval! % 1, 0);
    expect(interval, greaterThanOrEqualTo(1));
  });

  testWidgets('This week header stays on the current week for every range', (
    t,
  ) async {
    await _pump(t, const OverviewScreen());
    for (final p in ['6M', 'Year', 'All', '3M']) {
      await t.tap(find.text(p));
      await _settle(t);
      expect(find.text('2 500 kg'), findsOneWidget, reason: p);
    }
  });

  testWidgets('muscle volume row fits six-digit totals in its box', (t) async {
    await _pump(
      t,
      const MuscleVolumeScreen(),
      extraSeed: (db) => _workout(
        db,
        DateTime(2026, 11, 24, 9),
        const Duration(hours: 1),
        'Bench',
        [(1000, 200)],
      ),
    );
    final text = find.descendant(
      of: find.byKey(const Key('muscle-row-chest')),
      matching: find.textContaining('202 000'),
    );
    expect(text, findsWidgets);
    final box = find.ancestor(of: text.first, matching: find.byType(FittedBox));
    expect(box, findsOneWidget);
    expect(t.getSize(box).height, lessThan(30));
  });

  testWidgets('Progress tab has Overview and Muscle volume tiles', (t) async {
    await _pump(t, const ProgressTab());
    await t.tap(find.text('Training'));
    await _settle(t);
    await t.tap(find.text('Overview'));
    await _settle(t);
    expect(find.byType(OverviewScreen), findsOneWidget);
    await t.pageBack();
    await _settle(t);
    await t.tap(find.text('Muscle volume'));
    await _settle(t);
    expect(find.byType(MuscleVolumeScreen), findsOneWidget);
  });
}
