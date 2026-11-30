import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/domain/prefill.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/domain/units.dart';
import 'package:record_to_fit/ui/settings/settings_screen.dart';
import 'package:record_to_fit/ui/workout/active_workout_screen.dart'
    show lastTimeText;
import 'package:record_to_fit/ui/workout/set_entry.dart';
import 'package:record_to_fit/ui/workout/workout_detail_screen.dart'
    show describeSet;

Widget _wrap(Widget child) => MaterialApp(
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

WorkoutSet _set({
  double? rpe,
  bool warmup = false,
  double? weightKg = 80,
  int reps = 8,
}) => WorkoutSet(
  id: 1,
  workoutId: 1,
  exerciseId: 'bench',
  exerciseOrder: 0,
  setIndex: 0,
  setType: SetType.weightReps,
  weightKg: weightKg,
  reps: reps,
  seconds: null,
  isWarmup: warmup,
  completedAt: DateTime(2026, 3, 1),
  rpe: rpe,
);

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await t.pump();
  }
}

void main() {
  group('set entry chips', () {
    Future<SetValues?> done(
      WidgetTester t, {
      SetValues initial = const SetValues(weightKg: 80, reps: 8),
      bool trackRpe = true,
      List<Key> taps = const [],
    }) async {
      SetValues? got;
      await t.pumpWidget(
        _wrap(
          SetEntry(
            type: SetType.weightReps,
            initial: initial,
            unit: WeightUnit.kg,
            trackRpe: trackRpe,
            onDone: (v, {warmup = false}) => got = v,
          ),
        ),
      );
      for (final k in taps) {
        await t.tap(find.byKey(k));
        await t.pump();
      }
      await t.tap(find.byKey(const Key('set-done')));
      return got;
    }

    testWidgets('default is none and saves null', (t) async {
      final v = await done(t);
      expect(v!.rpe, isNull);
      expect(
        t.widget<ChoiceChip>(find.byKey(const Key('rpe-none'))).selected,
        isTrue,
      );
    });

    testWidgets('offers every choice', (t) async {
      await done(t);
      for (final k in ['6', '7', '7.5', '8', '8.5', '9', '9.5', '10']) {
        expect(find.byKey(Key('rpe-$k')), findsOneWidget, reason: k);
      }
    });

    testWidgets('a tapped chip is saved with the set', (t) async {
      final v = await done(t, taps: [const Key('rpe-8.5')]);
      expect(v!.rpe, 8.5);
      expect(v.reps, 8);
    });

    testWidgets('whole numbers are saved as doubles, dash clears', (t) async {
      expect((await done(t, taps: [const Key('rpe-10')]))!.rpe, 10);
      final cleared = await done(
        t,
        taps: [const Key('rpe-7'), const Key('rpe-none')],
      );
      expect(cleared!.rpe, isNull);
    });

    testWidgets('editing starts from the stored rpe', (t) async {
      final v = await done(
        t,
        initial: const SetValues(weightKg: 80, reps: 8, rpe: 9.5),
      );
      expect(v!.rpe, 9.5);
    });

    testWidgets('tracking off hides the chips and keeps the stored rpe', (
      t,
    ) async {
      final v = await done(
        t,
        trackRpe: false,
        initial: const SetValues(weightKg: 80, reps: 8, rpe: 9),
      );
      expect(find.byKey(const Key('rpe-none')), findsNothing);
      expect(find.text('RPE'), findsNothing);
      expect(v!.rpe, 9);
    });

    testWidgets('tracking off and no stored rpe saves null', (t) async {
      final v = await done(t, trackRpe: false);
      expect(v!.rpe, isNull);
    });
  });

  group('display', () {
    test('formatRpe', () {
      expect(formatRpe(8), '8');
      expect(formatRpe(8.5), '8.5');
      expect(formatRpe(10), '10');
    });

    test('describeSet shows @ rpe, before the warm-up tag', () {
      expect(describeSet(_set(rpe: 8.5), WeightUnit.kg), '80 kg × 8 @ 8.5');
      expect(describeSet(_set(rpe: 9), WeightUnit.kg), '80 kg × 8 @ 9');
      expect(describeSet(_set(), WeightUnit.kg), '80 kg × 8');
      expect(
        describeSet(_set(rpe: 6, warmup: true), WeightUnit.kg),
        '80 kg × 8 @ 6 (warm-up)',
      );
    });

    test('last-time text shows @ rpe per set', () {
      final text = lastTimeText([
        _set(rpe: 8),
        _set(rpe: 8.5),
        _set(),
      ], WeightUnit.kg);
      expect(text, 'Last time: 80 kg × 8 @ 8, 80 × 8 @ 8.5, 80 × 8');
    });
  });

  testWidgets('settings: Track RPE is on by default and can be turned off', (
    t,
  ) async {
    final db = AppDatabase.forTesting();
    await t.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await _settle(t);
    final repo = ProviderScope.containerOf(
      t.element(find.byType(SettingsScreen)),
    ).read(settingsRepoProvider);
    final tile = find.byKey(const Key('track-rpe'));
    await t.scrollUntilVisible(
      tile,
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(t.widget<SwitchListTile>(tile).value, isTrue);
    expect(await t.runAsync(repo.trackRpe), isTrue);
    await t.ensureVisible(tile);
    await t.pump();
    await t.tap(tile);
    await _settle(t);
    expect(await t.runAsync(repo.trackRpe), isFalse);
    expect(t.widget<SwitchListTile>(tile).value, isFalse);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  });
}
