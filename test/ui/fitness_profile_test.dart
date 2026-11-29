import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/domain/body_fat.dart';
import 'package:record_to_fit/domain/fitness_levels.dart';
import 'package:record_to_fit/ui/progress/fitness_profile_screen.dart';
import 'package:record_to_fit/ui/progress/fitness_providers.dart';
import 'package:record_to_fit/ui/progress/measurement_providers.dart';
import 'package:record_to_fit/ui/progress/progress_prefs.dart';
import 'package:record_to_fit/ui/progress/progress_tab.dart';

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 5; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await t.pump();
  }
}

Future<void> _tall(WidgetTester t) async {
  t.view.physicalSize = const Size(800, 2400);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

Future<void> _pumpWith(
  WidgetTester t, {
  required FitnessProfile profile,
  required BodyProfile body,
  List<BodyFatSeries> sources = const [],
}) async {
  await _tall(t);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        fitnessProfileProvider.overrideWith((ref) async => profile),
        bodyProfileProvider.overrideWith((ref) => Stream.value(body)),
        bodyFatSourcesProvider.overrideWith((ref) => Stream.value(sources)),
      ],
      child: const MaterialApp(home: FitnessProfileScreen()),
    ),
  );
  await _settle(t);
}

const _full = BodyProfile(sex: Sex.male, heightCm: 180);

void main() {
  const none = ComponentLevel(reason: notEnoughData);
  final levels = {
    FitnessComponent.strength: const ComponentLevel(
      level: 62,
      daysSinceActivity: 2,
      changePct: 24,
    ),
    FitnessComponent.endurance: none,
    FitnessComponent.cardio: const ComponentLevel(
      level: 40,
      daysSinceActivity: 21,
      stale: true,
      nowValue: 30,
      baseValue: 50,
      changePct: -40,
    ),
    FitnessComponent.flexibility: none,
    FitnessComponent.bodyFat: const ComponentLevel(
      level: 55,
      daysSinceActivity: 20,
      stale: true,
      nowValue: 18,
      baseValue: 20,
      changePct: -10,
    ),
  };
  final profile = FitnessProfile(now: levels, monthAgo: levels);

  testWidgets('radar has five axes, levels, labels and badges', (t) async {
    await _pumpWith(t, profile: profile, body: _full);
    final chart = t.widget<RadarChart>(find.byType(RadarChart));
    final shown = chart.data.dataSets.last;
    expect(shown.dataEntries.length, 5);
    expect(shown.dataEntries.map((e) => e.value), [62, 50, 40, 50, 55]);
    expect(find.text('62'), findsOneWidget);
    expect(find.text('—'), findsNWidgets(2));
    expect(find.text('Not enough data yet'), findsNWidgets(2));
    expect(find.text('⏳ 21 days'), findsOneWidget);
    expect(find.text('⏳ measure again'), findsOneWidget);
    expect(find.text('Set up body profile'), findsNothing);
  });

  testWidgets('a brand-new user sees a neutral polygon and no outline', (
    t,
  ) async {
    final empty = {for (final c in FitnessComponent.values) c: none};
    await _pumpWith(
      t,
      profile: FitnessProfile(now: empty, monthAgo: empty),
      body: _full,
    );
    final sets = t.widget<RadarChart>(find.byType(RadarChart)).data.dataSets;
    expect(sets.length, 3); // two scale sets + current polygon, no outline
    expect(sets.last.dataEntries.map((e) => e.value), everyElement(50));
    expect(find.text('—'), findsNWidgets(5));
  });

  testWidgets('a missing outline axis follows the current polygon', (t) async {
    final before = {...levels, FitnessComponent.strength: none};
    await _pumpWith(
      t,
      profile: FitnessProfile(now: levels, monthAgo: before),
      body: _full,
    );
    final sets = t.widget<RadarChart>(find.byType(RadarChart)).data.dataSets;
    expect(sets.length, 4);
    expect(sets[2].dataEntries.first.value, 62);
  });

  testWidgets('tapping an axis shows what counts and now vs before', (t) async {
    await _pumpWith(t, profile: profile, body: _full);
    await t.tap(find.byKey(const Key('axis-cardio')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Minutes of cardio'), findsOneWidget);
    expect(find.text('Now: 30.0 min/week'), findsOneWidget);
    expect(find.text('3 months ago: 50.0 min/week'), findsOneWidget);
  });

  testWidgets('body profile prompt when sex or height is missing', (t) async {
    await _pumpWith(t, profile: profile, body: const BodyProfile());
    expect(find.text('Set up body profile'), findsOneWidget);
  });

  testWidgets('body fat tile and detail name the source', (t) async {
    final withSource = {
      ...levels,
      FitnessComponent.bodyFat: const ComponentLevel(
        level: 55,
        daysSinceActivity: 2,
        nowValue: 90,
        baseValue: 100,
        source: BodyFatSource.waist,
      ),
    };
    await _pumpWith(
      t,
      profile: FitnessProfile(now: withSource, monthAgo: withSource),
      body: _full,
    );
    expect(find.text('from waist size'), findsOneWidget);
    await t.tap(find.byKey(const Key('axis-bodyFat')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Now: 90.0 cm'), findsOneWidget);
  });

  testWidgets('no body profile prompt when a waist series exists', (t) async {
    await _pumpWith(
      t,
      profile: profile,
      body: const BodyProfile(),
      sources: [
        BodyFatSeries(BodyFatSource.waist, [(DateTime(2026, 11, 1), 90.0)]),
      ],
    );
    expect(find.text('Set up body profile'), findsNothing);
  });

  testWidgets('real data path: empty history shows not enough data', (t) async {
    await _tall(t);
    final db = AppDatabase.forTesting();
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          routinePhaseTagsProvider.overrideWith((ref) async => const {}),
        ],
        child: const MaterialApp(home: FitnessProfileScreen()),
      ),
    );
    await _settle(t);
    expect(find.byType(RadarChart), findsOneWidget);
    expect(find.text('Not enough data yet'), findsNWidgets(4));
    expect(find.text('Set up body profile'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  });

  testWidgets('Progress tab has a Fitness profile tile', (t) async {
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          fitnessProfileProvider.overrideWith((ref) async => profile),
          bodyProfileProvider.overrideWith((ref) => Stream.value(_full)),
          progressPrefsProvider.overrideWith(
            (ref) => Stream.value(const ProgressPrefs(tab: 'training')),
          ),
        ],
        child: const MaterialApp(home: ProgressTab()),
      ),
    );
    await _settle(t);
    await t.tap(find.text('Fitness profile'));
    await _settle(t);
    expect(find.byType(RadarChart), findsOneWidget);
  });
}
