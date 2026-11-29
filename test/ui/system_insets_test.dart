import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/ui/library/custom_exercise_form.dart';
import 'package:record_to_fit/ui/library/exercise_detail_screen.dart';
import 'package:record_to_fit/ui/progress/measurements_screen.dart';
import 'package:record_to_fit/ui/routines/routines_screen.dart';
import 'package:record_to_fit/ui/settings/settings_screen.dart';

const _inset = 48.0;
const _screenH = 800.0;

/// Pumps [screen] the way an edge-to-edge Android phone reports itself: a
/// 48 px gesture/nav bar overlaying the bottom of the window.
Future<AppDatabase> _pump(
  WidgetTester t,
  Widget screen, {
  Future<void> Function(AppDatabase db)? seed,
}) async {
  t.view.physicalSize = const Size(800, _screenH);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final db = AppDatabase.forTesting();
  if (seed != null) await t.runAsync(() => seed(db));
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        appDocsDirProvider.overrideWithValue(Directory.systemTemp),
      ],
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: const EdgeInsets.only(bottom: _inset),
            viewPadding: const EdgeInsets.only(bottom: _inset),
          ),
          child: child!,
        ),
        home: screen,
      ),
    ),
  );
  for (var i = 0; i < 6; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await t.pump();
  }
  return db;
}

Future<void> _close(WidgetTester t, AppDatabase db) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(milliseconds: 1));
  await t.runAsync(db.close);
}

/// Scrolls the first scrollable to its end and returns the lowest bottom edge
/// of any on-screen text in it.
Future<double> _lowestTextAfterScrollToEnd(WidgetTester t) async {
  final scrollable = find.byType(Scrollable).first;
  final pos = t.state<ScrollableState>(scrollable).position;
  for (var i = 0; i < 4; i++) {
    pos.jumpTo(pos.maxScrollExtent);
    await t.pump();
  }
  var lowest = 0.0;
  for (final e
      in find
          .descendant(of: scrollable, matching: find.byType(Text))
          .evaluate()) {
    final box = e.renderObject! as RenderBox;
    final b = box.localToGlobal(Offset(0, box.size.height)).dy;
    if (b <= _screenH && b > lowest) lowest = b;
  }
  return lowest;
}

void main() {
  testWidgets('settings: last row clears the system navigation', (t) async {
    final db = await _pump(t, const SettingsScreen());
    expect(
      await _lowestTextAfterScrollToEnd(t),
      lessThanOrEqualTo(_screenH - _inset),
    );
    await _close(t, db);
  });

  testWidgets('custom exercise form: last field clears the inset', (t) async {
    final db = await _pump(t, const CustomExerciseForm());
    expect(
      await _lowestTextAfterScrollToEnd(t),
      lessThanOrEqualTo(_screenH - _inset),
    );
    await _close(t, db);
  });

  testWidgets('log measurements: last field clears the inset', (t) async {
    final db = await _pump(t, const LogMeasurementsScreen());
    expect(
      await _lowestTextAfterScrollToEnd(t),
      lessThanOrEqualTo(_screenH - _inset),
    );
    await _close(t, db);
  });

  testWidgets('manage types: last row clears the inset', (t) async {
    final db = await _pump(t, const ManageTypesScreen());
    expect(
      await _lowestTextAfterScrollToEnd(t),
      lessThanOrEqualTo(_screenH - _inset),
    );
    await _close(t, db);
  });

  testWidgets('routines list: last card clears the inset and the FAB', (
    t,
  ) async {
    final db = await _pump(
      t,
      const RoutinesScreen(),
      seed: (db) async {
        final repo = RoutineRepo(db);
        for (var i = 0; i < 12; i++) {
          await repo.create('Routine $i');
        }
      },
    );
    final lowest = await _lowestTextAfterScrollToEnd(t);
    expect(lowest, lessThanOrEqualTo(_screenH - _inset));
    final fab = t.getTopLeft(find.byType(FloatingActionButton)).dy;
    expect(lowest, lessThanOrEqualTo(fab));
    await _close(t, db);
  });

  testWidgets('picker-mode Add to routine button sits above the inset', (
    t,
  ) async {
    final db = await _pump(
      t,
      const ExerciseDetailScreen(exerciseId: 'a', addToRoutineId: 1),
      seed: (db) async {
        await db
            .into(db.exercises)
            .insert(
              ExercisesCompanion.insert(
                id: 'a',
                name: 'Bench',
                category: 'strength',
                primaryMuscles: const ['chest'],
                secondaryMuscles: const [],
                instructions: const [],
                images: const [],
                setType: SetType.weightReps,
                isCustom: false,
              ),
            );
        await RoutineRepo(db).create('Push');
      },
    );
    final button = find.text('Add to routine').last;
    expect(t.getBottomLeft(button).dy, lessThanOrEqualTo(_screenH - _inset));
    await _close(t, db);
  });
}
