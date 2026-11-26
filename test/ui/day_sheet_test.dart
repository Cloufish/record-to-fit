import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/plan_repo.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/platform/permissions.dart';
import 'package:record_to_fit/platform/rest_alarm.dart';
import 'package:record_to_fit/platform/workout_service.dart';
import 'package:record_to_fit/ui/workout/active_workout_screen.dart';
import 'package:record_to_fit/domain/plan.dart';
import 'package:record_to_fit/ui/workout/calendar_section.dart';

class _FlipChecker implements PermissionChecker {
  var granted = false;
  @override
  Future<Map<PermissionItem, bool>> checkAll() async => {
    for (final p in PermissionItem.values) p: granted,
  };
  @override
  Future<void> request(PermissionItem item) async => granted = true;
  @override
  Future<void> acknowledgeColorOs() async {}
}

class _NoopAlarm implements RestAlarmScheduler {
  @override
  Future<void> scheduleAt(DateTime at, {required String exerciseName}) async {}
  @override
  Future<void> cancel() async {}
  @override
  Future<void> clearShown() async {}
}

class _NoopService implements WorkoutService {
  @override
  Future<void> show(WorkoutNotice notice) async {}
  @override
  Future<void> stop() async {}
}

void main() {
  testWidgets('Move to opens the picker when today is also planned', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase.forTesting();
    // Wednesday 2026-11-04 and Friday the 6th are both planned.
    final today = DateTime(2026, 11, 4, 10);
    await tester.runAsync(
      () => PlanRepo(db, () => DateTime(2026, 11, 1, 9)).setWeeklyPattern({
        for (var w = 1; w <= 7; w++) w: PatternDay(planned: w == 3 || w == 5),
      }),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          workoutClockProvider.overrideWithValue(() => today),
        ],
        child: const MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: CalendarSection())),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }

    await tester.tap(find.byKey(const Key('day-6')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('day-move')));
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(tester.takeException(), isNull);
    expect(find.byType(DatePickerDialog), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.runAsync(db.close);
  });

  testWidgets('today sheet Start works through the permission checklist', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase.forTesting();
    final today = DateTime(2026, 11, 4, 10);
    final routineId = await tester.runAsync(() async {
      await PlanRepo(db, () => DateTime(2026, 11, 1, 9)).setWeeklyPattern({
        for (var w = 1; w <= 7; w++) w: PatternDay(planned: w == 3),
      });
      final routines = RoutineRepo(db);
      final id = await routines.create('Push Day');
      await PlanRepo(db, () => today).planOn(DateTime(2026, 11, 4), id);
      return id;
    });
    expect(routineId, isNotNull);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          workoutClockProvider.overrideWithValue(() => today),
          restAlarmProvider.overrideWithValue(_NoopAlarm()),
          workoutServiceProvider.overrideWithValue(_NoopService()),
          permissionCheckerProvider.overrideWithValue(_FlipChecker()),
        ],
        child: const MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: CalendarSection())),
        ),
      ),
    );
    Future<void> settle() async {
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await settle();
    await tester.tap(find.byKey(const Key('day-4')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('day-start-planned')));
    await settle();
    expect(find.text('Before you start'), findsOneWidget);
    await tester.tap(find.text('Fix').first);
    await settle();
    await tester.tap(find.text('Continue'));
    await settle();

    expect(tester.takeException(), isNull);
    expect(find.byType(ActiveWorkoutScreen), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.runAsync(db.close);
  });
}
