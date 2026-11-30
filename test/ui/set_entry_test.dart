import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/domain/plates.dart';
import 'package:record_to_fit/domain/prefill.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/domain/units.dart';
import 'package:record_to_fit/ui/workout/set_entry.dart';

Widget wrap(Widget child) =>
    MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child)));

void main() {
  testWidgets('weightReps shows weight and reps prefilled, done returns kg', (
    t,
  ) async {
    SetValues? got;
    await t.pumpWidget(wrap(SetEntry(
      type: SetType.weightReps,
      initial: const SetValues(weightKg: 80, reps: 8),
      unit: WeightUnit.kg,
      onDone: (v, {warmup = false}) => got = v,
    )));
    expect(find.text('80'), findsOneWidget);
    expect(find.widgetWithText(TextField, '8'), findsOneWidget);
    await t.tap(find.byKey(const Key('set-done')));
    expect(got!.weightKg, 80);
    expect(got!.reps, 8);
  });

  testWidgets('lb entry converts to kg', (t) async {
    SetValues? got;
    await t.pumpWidget(wrap(SetEntry(
      type: SetType.weightReps,
      initial: const SetValues(weightKg: 100, reps: 5),
      unit: WeightUnit.lb,
      onDone: (v, {warmup = false}) => got = v,
    )));
    expect(find.text('220.5'), findsOneWidget);
    await t.tap(find.byKey(const Key('set-done')));
    expect(got!.weightKg, closeTo(100, 0.05));
  });

  testWidgets('weight stepper moves 2.5 kg and 5 lb', (t) async {
    SetValues? got;
    await t.pumpWidget(wrap(SetEntry(
      type: SetType.weightReps,
      initial: const SetValues(weightKg: 80, reps: 8),
      unit: WeightUnit.kg,
      onDone: (v, {warmup = false}) => got = v,
    )));
    await t.tap(find.byKey(const Key('weight-plus')));
    await t.pump();
    expect(find.text('82.5'), findsOneWidget);
    await t.tap(find.byKey(const Key('set-done')));
    expect(got!.weightKg, 82.5);

    await t.pumpWidget(wrap(SetEntry(
      key: const ValueKey('lb'),
      type: SetType.weightReps,
      initial: const SetValues(weightKg: 45.359237, reps: 8), // 100 lb
      unit: WeightUnit.lb,
      onDone: (v, {warmup = false}) => got = v,
    )));
    await t.tap(find.byKey(const Key('weight-minus')));
    await t.pump();
    expect(find.text('95'), findsOneWidget);
  });

  testWidgets('timed splits into min/sec and returns total seconds', (t) async {
    SetValues? got;
    await t.pumpWidget(wrap(SetEntry(
      type: SetType.timed,
      initial: const SetValues(seconds: 605),
      unit: WeightUnit.kg,
      onDone: (v, {warmup = false}) => got = v,
    )));
    expect(find.widgetWithText(TextField, '10'), findsOneWidget);
    expect(find.widgetWithText(TextField, '5'), findsOneWidget);
    await t.enterText(find.byKey(const Key('minutes-field')), '2');
    await t.enterText(find.byKey(const Key('seconds-field')), '30');
    await t.tap(find.byKey(const Key('set-done')));
    expect(got!.seconds, 150);
  });

  testWidgets('timed rejects sec above 59 and zero total', (t) async {
    SetValues? got;
    await t.pumpWidget(wrap(SetEntry(
      type: SetType.timed,
      initial: const SetValues(seconds: 60),
      unit: WeightUnit.kg,
      onDone: (v, {warmup = false}) => got = v,
    )));
    await t.enterText(find.byKey(const Key('seconds-field')), '75');
    await t.pump();
    await t.tap(find.byKey(const Key('set-done')));
    expect(got, isNull);
    final state = t.state<SetEntryState>(find.byType(SetEntry));
    expect(state.pending, isNull);
    await t.enterText(find.byKey(const Key('minutes-field')), '0');
    await t.enterText(find.byKey(const Key('seconds-field')), '0');
    await t.pump();
    expect(state.pending, isNull);
  });

  testWidgets('timed plus/minus 30 s carries across the minute', (t) async {
    SetValues? got;
    await t.pumpWidget(wrap(SetEntry(
      type: SetType.timed,
      initial: const SetValues(seconds: 45),
      unit: WeightUnit.kg,
      onDone: (v, {warmup = false}) => got = v,
    )));
    await t.tap(find.byKey(const Key('seconds-plus')));
    await t.pump();
    await t.tap(find.byKey(const Key('set-done')));
    expect(got!.seconds, 75);
    await t.tap(find.byKey(const Key('seconds-minus')));
    await t.tap(find.byKey(const Key('seconds-minus')));
    await t.pump();
    await t.tap(find.byKey(const Key('set-done')));
    expect(got!.seconds, 15);
  });

  testWidgets('timed shows seconds only', (t) async {
    SetValues? got;
    await t.pumpWidget(wrap(SetEntry(
      type: SetType.timed,
      initial: const SetValues(seconds: 45),
      unit: WeightUnit.kg,
      onDone: (v, {warmup = false}) => got = v,
    )));
    expect(find.byKey(const Key('weight-field')), findsNothing);
    expect(find.byKey(const Key('reps-field')), findsNothing);
    expect(find.text('45'), findsOneWidget);
    expect(find.byKey(const Key('minutes-field')), findsOneWidget);
    await t.tap(find.byKey(const Key('set-done')));
    expect(got!.seconds, 45);
    expect(got!.weightKg, isNull);
  });

  testWidgets('bodyweight added weight is optional', (t) async {
    SetValues? got;
    await t.pumpWidget(wrap(SetEntry(
      type: SetType.bodyweightReps,
      initial: const SetValues(reps: 12),
      unit: WeightUnit.kg,
      onDone: (v, {warmup = false}) => got = v,
    )));
    expect(find.text('Added weight (kg)'), findsOneWidget);
    await t.tap(find.byKey(const Key('set-done')));
    expect(got!.reps, 12);
    expect(got!.weightKg, isNull);
  });

  testWidgets('assisted labels weight as assistance', (t) async {
    await t.pumpWidget(wrap(SetEntry(
      type: SetType.assisted,
      initial: const SetValues(weightKg: 20, reps: 6),
      unit: WeightUnit.kg,
      onDone: (v, {warmup = false}) {},
    )));
    expect(find.text('Assistance (kg)'), findsOneWidget);
  });

  testWidgets('warm-up toggle is passed to onDone; busy disables done', (
    t,
  ) async {
    var warm = false;
    await t.pumpWidget(wrap(SetEntry(
      type: SetType.weightReps,
      initial: const SetValues(weightKg: 20, reps: 10),
      unit: WeightUnit.kg,
      onDone: (v, {warmup = false}) => warm = warmup,
    )));
    await t.tap(find.byKey(const Key('warmup-toggle')));
    await t.pump();
    await t.tap(find.byKey(const Key('set-done')));
    expect(warm, isTrue);

    var calls = 0;
    await t.pumpWidget(wrap(SetEntry(
      key: const ValueKey('busy'),
      type: SetType.weightReps,
      initial: const SetValues(weightKg: 20, reps: 10),
      unit: WeightUnit.kg,
      busy: true,
      onDone: (v, {warmup = false}) => calls++,
    )));
    await t.tap(find.byKey(const Key('set-done')), warnIfMissed: false);
    expect(calls, 0);
  });

  testWidgets('decimal comma is read as a decimal point', (t) async {
    SetValues? got;
    await t.pumpWidget(wrap(SetEntry(
      type: SetType.weightReps,
      initial: const SetValues(weightKg: 80, reps: 8),
      unit: WeightUnit.kg,
      onDone: (v, {warmup = false}) => got = v,
    )));
    await t.enterText(find.byKey(const Key('weight-field')), '82,5');
    await t.pump();
    await t.tap(find.byKey(const Key('set-done')));
    expect(got!.weightKg, 82.5);
  });

  testWidgets('malformed weight disables Done', (t) async {
    SetValues? got;
    await t.pumpWidget(wrap(SetEntry(
      type: SetType.weightReps,
      initial: const SetValues(weightKg: 80, reps: 8),
      unit: WeightUnit.kg,
      onDone: (v, {warmup = false}) => got = v,
    )));
    await t.enterText(find.byKey(const Key('weight-field')), '8.2.5');
    await t.pump();
    expect(find.text('Not a number'), findsOneWidget);
    await t.tap(find.byKey(const Key('set-done')), warnIfMissed: false);
    expect(got, isNull);
  });

  group('plate line', () {
    final kgPlates = PlateConfig.defaults(WeightUnit.kg);

    Widget entry({PlateConfig? plates, bool ez = false, double kg = 60}) =>
        wrap(
          SetEntry(
            type: SetType.weightReps,
            initial: SetValues(weightKg: kg, reps: 5),
            unit: WeightUnit.kg,
            plates: plates,
            ezBar: ez,
            onDone: (v, {warmup = false}) {},
          ),
        );

    testWidgets('shows per-side plates and follows the typed weight', (
      t,
    ) async {
      await t.pumpWidget(entry(plates: kgPlates));
      expect(find.text('🏋 per side: 20'), findsOneWidget);
      await t.enterText(find.byKey(const Key('weight-field')), '81');
      await t.pump();
      expect(
        find.text('🏋 closest: 80 kg — per side: 25 + 5'),
        findsOneWidget,
      );
      await t.enterText(find.byKey(const Key('weight-field')), '20');
      await t.pump();
      expect(find.text('🏋 bar only'), findsOneWidget);
      await t.enterText(find.byKey(const Key('weight-field')), '10');
      await t.pump();
      expect(find.byKey(const Key('plate-line')), findsNothing);
    });

    testWidgets('uses the EZ bar weight', (t) async {
      await t.pumpWidget(entry(plates: kgPlates, ez: true, kg: 40));
      expect(find.text('🏋 per side: 15'), findsOneWidget);
    });

    testWidgets('hidden without a plate config (non-barbell exercise)', (
      t,
    ) async {
      await t.pumpWidget(entry());
      expect(find.byKey(const Key('plate-line')), findsNothing);
    });
  });
}
