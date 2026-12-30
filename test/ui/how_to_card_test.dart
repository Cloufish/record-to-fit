import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/app_shell.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/platform/permissions.dart';
import 'package:record_to_fit/platform/rest_alarm.dart';
import 'package:record_to_fit/platform/screen_awake.dart';
import 'package:record_to_fit/platform/workout_service.dart';
import 'package:record_to_fit/ui/library/youtube_link.dart';

import 'workout_header_helper.dart';

class _Alarm implements RestAlarmScheduler {
  @override
  Future<void> scheduleAt(DateTime at, {required String exerciseName}) async {}
  @override
  Future<void> cancel() async {}
  @override
  Future<void> clearShown() async {}
}

class _Service implements WorkoutService {
  @override
  Future<void> show(WorkoutNotice notice) async {}
  @override
  Future<void> stop() async {}
}

class _Granted implements PermissionChecker {
  @override
  Future<Map<PermissionItem, bool>> checkAll() async => {
    for (final p in PermissionItem.values) p: true,
  };
  @override
  Future<void> request(PermissionItem item) async {}
  @override
  Future<void> acknowledgeColorOs() async {}
}

class _Awake implements ScreenAwake {
  @override
  Future<void> enable() async {}
  @override
  Future<void> disable() async {}
}

class _Opener implements LinkOpener {
  final opened = <Uri>[];
  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return true;
  }
}

void main() {
  late AppDatabase db;
  late _Opener opener;

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  setUp(() async {
    opener = _Opener();
    db = AppDatabase.forTesting();
    await db
        .into(db.exercises)
        .insert(
          ExercisesCompanion.insert(
            id: 'a',
            name: 'Bench Press',
            category: 'strength',
            primaryMuscles: const ['chest'],
            secondaryMuscles: const [],
            instructions: const ['Lie on the bench', 'Press the bar up'],
            images: const [],
            setType: SetType.weightReps,
            isCustom: false,
          ),
        );
    final routines = RoutineRepo(db);
    final id = await routines.create('Push Day');
    await routines.addExercise(id, 'a');
  });

  Future<void> pumpWorkout(WidgetTester t) async {
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          restAlarmProvider.overrideWithValue(_Alarm()),
          workoutServiceProvider.overrideWithValue(_Service()),
          permissionCheckerProvider.overrideWithValue(_Granted()),
          screenAwakeProvider.overrideWithValue(_Awake()),
          linkOpenerProvider.overrideWithValue(opener),
        ],
        child: const MaterialApp(home: AppShell()),
      ),
    );
    await settle(t);
    await t.tap(find.text('Start'));
    await settle(t);
  }

  Future<void> teardown(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  }

  Future<void> logSet(WidgetTester t) async {
    await t.tap(find.byKey(const Key('set-done')));
    await settle(t);
    await t.tap(find.byKey(const Key('rest-skip')));
    await settle(t);
  }

  testWidgets('open on every set until the owner hides it', (t) async {
    await pumpWorkout(t);
    expect(find.text('1. Lie on the bench'), findsOneWidget);
    expect(find.text('Search on YouTube'), findsOneWidget);

    await logSet(t);
    expectWorkoutHeader('Bench Press', 'Set 2 of 3');
    expect(find.text('1. Lie on the bench'), findsOneWidget);

    // Hidden by hand stays hidden on the next set.
    await t.tap(find.byKey(const Key('how-to-toggle')));
    await settle(t);
    expect(find.text('1. Lie on the bench'), findsNothing);
    await logSet(t);
    expectWorkoutHeader('Bench Press', 'Set 3 of 3');
    expect(find.byKey(const Key('how-to-card')), findsOneWidget);
    expect(find.text('1. Lie on the bench'), findsNothing);

    // Opening it again sticks too.
    await t.tap(find.byKey(const Key('how-to-toggle')));
    await settle(t);
    expect(find.text('1. Lie on the bench'), findsOneWidget);
    await teardown(t);
  });

  testWidgets('hidden for one exercise is remembered for the next workout', (
    t,
  ) async {
    await t.runAsync(() => SettingsRepo(db).setHowToHidden('a', true));
    await pumpWorkout(t);
    expect(find.byKey(const Key('how-to-card')), findsOneWidget);
    expect(find.text('1. Lie on the bench'), findsNothing);
    await teardown(t);
  });

  testWidgets('hiding it for another exercise changes nothing here', (t) async {
    await t.runAsync(() => SettingsRepo(db).setHowToHidden('b', true));
    await pumpWorkout(t);
    expect(find.text('1. Lie on the bench'), findsOneWidget);
    await teardown(t);
  });

  testWidgets('Search on YouTube opens the link', (t) async {
    await pumpWorkout(t);
    await t.tap(find.byKey(const Key('how-to-youtube')));
    await settle(t);
    expect(opener.opened, [youtubeSearchUri('Bench Press')]);
    await teardown(t);
  });
}
