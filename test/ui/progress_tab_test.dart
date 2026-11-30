import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:record_to_fit/data/achievement_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/body_profile_migration.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/measurement_repo.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/domain/body_fat.dart';
import 'package:record_to_fit/ui/progress/measurements_screen.dart';
import 'package:record_to_fit/ui/progress/overview_screen.dart';
import 'package:record_to_fit/ui/progress/photos_screen.dart';
import 'package:record_to_fit/ui/progress/progress_tab.dart';

final _now = DateTime(2026, 11, 26, 12);

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 5; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await t.pump();
  }
}

late AppDatabase db;

Future<void> _mount(WidgetTester t, {List<Override> extra = const []}) async {
  t.view.physicalSize = const Size(800, 2400);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        appDocsDirProvider.overrideWithValue(Directory.systemTemp),
        workoutClockProvider.overrideWithValue(() => _now),
        ...extra,
      ],
      child: const MaterialApp(home: ProgressTab()),
    ),
  );
  await _settle(t);
}

Future<void> _teardown(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(milliseconds: 1));
  await t.runAsync(db.close);
}

Future<Map<String, int>> _types() async {
  final types = await MeasurementRepo(db).watchActiveTypes().first;
  return {for (final t in types) t.name: t.id};
}

Future<void> _photo(DateTime at, String pose) => db
    .into(db.progressPhotos)
    .insert(
      ProgressPhotosCompanion.insert(
        takenAt: at,
        pose: pose,
        relativePath: 'photos/${at.millisecondsSinceEpoch}-$pose.jpg',
      ),
    );

LineChartData _line(WidgetTester t) =>
    t.widget<LineChart>(find.byType(LineChart)).data;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  setUp(() => db = AppDatabase.forTesting());

  testWidgets('sub-tab switch persists', (t) async {
    await _mount(t);
    expect(find.text('Progress pictures'), findsOneWidget);
    expect(find.text('Achievements'), findsNothing);
    await t.tap(find.text('Training'));
    await _settle(t);
    for (final s in [
      'Overview',
      'Muscle volume',
      'Fitness profile',
      'Muscle balance',
      'Achievements',
      '0 / 33 earned',
    ]) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    expect(find.text('Progress pictures'), findsNothing);
    final prefs = (await t.runAsync(SettingsRepo(db).progressPrefs))!;
    expect(prefs.tab, 'training');

    await t.pumpWidget(const SizedBox());
    await _mount(t);
    expect(find.text('Achievements'), findsOneWidget);
    await _teardown(t);
  });

  testWidgets(
    "achievements card counts stored dates without evaluating history",
    (t) async {
      final spy = _SpyService();
      await t.runAsync(() async {
        await SettingsRepo(db).setProgressTab("training");
        await SettingsRepo(db).setAchievementDates({
          "workouts_1": DateTime(2026, 11, 1),
          "streak_5": DateTime(2026, 11, 2),
        });
      });
      await _mount(
        t,
        extra: [achievementServiceProvider.overrideWithValue(spy)],
      );
      expect(find.text("2 / 33 earned"), findsOneWidget);
      // Logging a set must not re-evaluate achievements while only Progress shows.
      await t.runAsync(() async {
        db.markTablesUpdated({db.workoutSets, db.workouts});
      });
      await t.pump(const Duration(seconds: 1));
      await _settle(t);
      expect(spy.loads, 0);
      await _teardown(t);
    },
  );

  testWidgets('training cards open their screens', (t) async {
    await _mount(t);
    await t.tap(find.text('Training'));
    await _settle(t);
    await t.tap(find.text('Overview'));
    await _settle(t);
    expect(find.byType(OverviewScreen), findsOneWidget);
    await _teardown(t);
  });

  testWidgets('chips switch chart and history; selection persists', (t) async {
    final ids = (await t.runAsync(_types))!;
    await t.runAsync(() async {
      final r = MeasurementRepo(db);
      await r.record(ids['Body weight']!, 80, DateTime(2026, 11, 1));
      await r.record(ids['Body weight']!, 79, DateTime(2026, 11, 10));
      await r.record(ids['Waist']!, 85, DateTime(2026, 11, 5));
      await r.record(ids['Waist']!, 84, DateTime(2026, 11, 12));
    });
    await _mount(t);
    // Default: body weight, newest first.
    expect(find.text('79 kg'), findsOneWidget);
    expect(find.text('80 kg'), findsOneWidget);
    expect(find.text('85 cm'), findsNothing);
    final tiles = t.widgetList<ListTile>(find.byType(ListTile));
    expect((tiles.first.title! as Text).data, '79 kg');
    expect(_line(t).lineBarsData.first.spots.length, 2);

    await t.tap(find.widgetWithText(ChoiceChip, 'Waist'));
    await _settle(t);
    expect(find.text('84 cm'), findsOneWidget);
    expect(find.text('85 cm'), findsOneWidget);
    expect(find.text('79 kg'), findsNothing);
    final prefs = (await t.runAsync(SettingsRepo(db).progressPrefs))!;
    expect(prefs.metric, 'type:${ids['Waist']}');

    await t.pumpWidget(const SizedBox());
    await _mount(t);
    expect(find.text('84 cm'), findsOneWidget);
    await _teardown(t);
  });

  testWidgets('range limits the chart but not the history', (t) async {
    final ids = (await t.runAsync(_types))!;
    await t.runAsync(() async {
      final r = MeasurementRepo(db);
      await r.record(ids['Body weight']!, 90, DateTime(2026, 1, 1));
      await r.record(ids['Body weight']!, 80, DateTime(2026, 11, 1));
      await r.record(ids['Body weight']!, 79, DateTime(2026, 11, 10));
    });
    await _mount(t);
    expect(_line(t).lineBarsData.first.spots.length, 2); // 3M default
    expect(find.text('90 kg'), findsOneWidget);
    await t.tap(find.text('All'));
    await _settle(t);
    expect(_line(t).lineBarsData.first.spots.length, 3);
    final prefs = (await t.runAsync(SettingsRepo(db).progressPrefs))!;
    expect(prefs.range, 'all');
    await _teardown(t);
  });

  testWidgets('camera icon on a date with a photo opens it', (t) async {
    final ids = (await t.runAsync(_types))!;
    await t.runAsync(() async {
      final r = MeasurementRepo(db);
      await r.record(ids['Body weight']!, 80, DateTime(2026, 11, 1, 8));
      await r.record(ids['Body weight']!, 79, DateTime(2026, 11, 10, 8));
      await _photo(DateTime(2026, 11, 10, 18), 'front');
    });
    await _mount(t);
    expect(find.byKey(const Key('photo-icon-2026-11-10')), findsOneWidget);
    expect(find.byKey(const Key('photo-icon-2026-11-01')), findsNothing);
    await t.tap(find.byKey(const Key('photo-icon-2026-11-10')));
    await _settle(t);
    expect(find.byType(PhotoViewScreen), findsOneWidget);
    await _teardown(t);
  });

  testWidgets('pictures row: first and latest front photo', (t) async {
    await t.runAsync(() async {
      await _photo(DateTime(2026, 9, 1), 'front');
      await _photo(DateTime(2026, 10, 1), 'front');
      await _photo(DateTime(2026, 11, 20), 'front');
      await _photo(DateTime(2026, 11, 25), 'side');
    });
    await _mount(t);
    expect(
      find.descendant(
        of: find.byKey(const Key('pic-first')),
        matching: find.text('2026-09-01'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('pic-latest')),
        matching: find.text('2026-11-20'),
      ),
      findsOneWidget,
    );
    expect(find.text('2026-11-25'), findsNothing);
    await t.tap(find.text('See all'));
    await _settle(t);
    expect(find.byType(PhotosScreen), findsOneWidget);
    await _teardown(t);
  });

  testWidgets('pictures row falls back to any pose', (t) async {
    await t.runAsync(() async {
      await _photo(DateTime(2026, 11, 3), 'side');
      await _photo(DateTime(2026, 11, 25), 'back');
    });
    await _mount(t);
    expect(find.text('2026-11-03'), findsOneWidget);
    expect(find.text('2026-11-25'), findsOneWidget);
    await _teardown(t);
  });

  testWidgets('empty states', (t) async {
    await _mount(t);
    expect(find.text('No progress photos yet'), findsOneWidget);
    expect(find.text('Take a photo'), findsOneWidget);
    expect(find.text('No entries yet'), findsOneWidget);
    await t.tap(find.text('Take a photo'));
    await _settle(t);
    expect(find.text('Camera'), findsOneWidget);
    expect(find.text('Gallery'), findsOneWidget);
    await _teardown(t);
  });

  testWidgets('derived body fat is read-only', (t) async {
    await t.runAsync(() => migrateBodyProfile(db));
    await t.runAsync(
      () => SettingsRepo(db).setBodyProfile(sex: Sex.male, heightCm: 178),
    );
    final roles = (await t.runAsync(SettingsRepo(db).measurementRoles))!;
    await t.runAsync(() async {
      await MeasurementRepo(
        db,
      ).recordMany({roles.waist!: 86, roles.neck!: 38}, DateTime(2026, 11, 1));
    });
    await _mount(t);
    await t.tap(find.widgetWithText(ChoiceChip, 'Body fat (est.)'));
    await _settle(t);
    expect(find.textContaining(' %'), findsWidgets);
    expect(find.byTooltip('Delete'), findsNothing);
    await t.tap(find.byType(ListTile));
    await _settle(t);
    expect(find.byType(AlertDialog), findsNothing);
    await _teardown(t);
  });

  testWidgets('tap entry edits, delete removes', (t) async {
    final ids = (await t.runAsync(_types))!;
    await t.runAsync(() async {
      final r = MeasurementRepo(db);
      await r.record(ids['Body weight']!, 80, DateTime(2026, 11, 1));
      await r.record(ids['Body weight']!, 79, DateTime(2026, 11, 10));
    });
    await _mount(t);
    await t.tap(find.text('79 kg'));
    await _settle(t);
    expect(find.text('Edit Body weight'), findsOneWidget);
    await t.enterText(find.byType(TextField), '78');
    await t.tap(find.text('Save'));
    await _settle(t);
    expect(find.text('78 kg'), findsOneWidget);
    await t.tap(find.byTooltip('Delete').first);
    await _settle(t);
    expect(find.text('78 kg'), findsNothing);
    await _teardown(t);
  });

  testWidgets('plus sheet offers log and photo actions', (t) async {
    await _mount(t);
    await t.tap(find.byKey(const Key('progress-add')));
    await _settle(t);
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Log measurements'), findsOneWidget);
    expect(find.text('Take progress photo'), findsOneWidget);
    await t.tap(find.text('Log measurements'));
    await _settle(t);
    expect(find.byType(LogMeasurementsScreen), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
    await t.pageBack();
    await _settle(t);
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byKey(const Key('progress-add')));
    await _settle(t);
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Take progress photo'));
    await _settle(t);
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Camera'), findsOneWidget);
    await _teardown(t);
  });
}

/// Counts evaluations of the whole history.
class _SpyService implements AchievementService {
  int loads = 0;

  @override
  Future<List<AchievementState>> load() async {
    loads++;
    return const [];
  }

  @override
  Future<void> backfillIfNeeded() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
