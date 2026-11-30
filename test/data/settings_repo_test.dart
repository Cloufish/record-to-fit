import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:flutter/services.dart';
import 'package:record_to_fit/domain/controller_actions.dart';
import 'package:record_to_fit/domain/muscles.dart';
import 'package:record_to_fit/domain/plates.dart';
import 'package:record_to_fit/domain/units.dart';

void main() {
  late AppDatabase db;
  late SettingsRepo repo;
  setUp(() {
    db = AppDatabase.forTesting();
    repo = SettingsRepo(db);
  });
  tearDown(() => db.close());

  test('settings fall back to defaults then persist', () async {
    expect(await repo.weightUnit(), WeightUnit.kg);
    expect((await repo.thresholds())[MuscleGroup.back], 10);
    await repo.setWeightUnit(WeightUnit.lb);
    await repo.setThreshold(MuscleGroup.neck, 4);
    expect(await repo.weightUnit(), WeightUnit.lb);
    expect((await repo.thresholds())[MuscleGroup.neck], 4);
  });

  test('a group with a default can be turned off and stays off', () async {
    await repo.setThreshold(MuscleGroup.back, null);
    final t = await repo.thresholds();
    expect(t[MuscleGroup.back], isNull);
    expect(t[MuscleGroup.chest], 10);
  });

  test('watchers emit updates', () async {
    final units = repo.watchWeightUnit();
    final expectation = expectLater(
      units,
      emitsInOrder([WeightUnit.kg, WeightUnit.lb]),
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await repo.setWeightUnit(WeightUnit.lb);
    await expectation;
    final th = await repo.watchThresholds().first;
    expect(th[MuscleGroup.neck], isNull);
  });

  test('setThreshold rejects values below 1', () async {
    expect(() => repo.setThreshold(MuscleGroup.chest, 0), throwsArgumentError);
    expect(() => repo.setThreshold(MuscleGroup.chest, -3), throwsArgumentError);
    expect((await repo.thresholds())[MuscleGroup.chest], 10);
  });

  test('resetThresholds restores defaults but keeps the unit', () async {
    await repo.setWeightUnit(WeightUnit.lb);
    await repo.setThreshold(MuscleGroup.chest, 3);
    await repo.setThreshold(MuscleGroup.neck, 5);
    await repo.setThreshold(MuscleGroup.back, null);
    await repo.resetThresholds();
    expect(await repo.thresholds(), defaultThresholds);
    expect(await repo.weightUnit(), WeightUnit.lb);
  });

  test('coloros_ack defaults false and persists', () async {
    expect(await repo.colorOsAck(), isFalse);
    await repo.setColorOsAck(true);
    expect(await repo.colorOsAck(), isTrue);
  });

  test('settings reject quiet hours and unordered times', () async {
    for (final times in [
      [400, 900, 1080],
      [660, 1320, 1080],
      [660, 660, 1080],
      [660, 900],
    ]) {
      expect(
        () => repo.setReminderSettings(
          ReminderSettings(enabled: true, minutesOfDay: times),
        ),
        throwsArgumentError,
        reason: '$times',
      );
    }
    expect(await repo.reminderSettings(), ReminderSettings.defaults);
  });

  test('reminder settings persist, edges allowed', () async {
    const s = ReminderSettings(enabled: false, minutesOfDay: [420, 900, 1319]);
    await repo.setReminderSettings(s);
    expect(await repo.reminderSettings(), s);
  });

  test('recent template ids keep the last 10; timezone persists', () async {
    expect(await repo.recentTemplateIds(), isEmpty);
    await repo.setRecentTemplateIds([for (var i = 0; i < 14; i++) 't$i']);
    expect(await repo.recentTemplateIds(), [
      for (var i = 4; i < 14; i++) 't$i',
    ]);
    expect(await repo.storedTimezone(), isNull);
    await repo.setStoredTimezone('Europe/Warsaw');
    expect(await repo.storedTimezone(), 'Europe/Warsaw');
  });

  test(
    'controller mapping defaults, round-trips and keeps cleared as none',
    () async {
      expect(await repo.controllerMapping(), ControllerMapping.defaults);
      final x = LogicalKeyboardKey.keyX.keyId;
      final m = ControllerMapping.defaults
          .assign(ControllerAction.skipRest, x)
          .clear(ControllerAction.completeSet);
      await repo.setControllerMapping(m);
      final back = await repo.controllerMapping();
      expect(back, m);
      expect(back.keys.containsKey(ControllerAction.completeSet), isFalse);
      expect(back.actionFor(x), ControllerAction.skipRest);
      expect(await repo.watchControllerMapping().first, m);
    },
  );

  test(
    'progression defaults to on with 2.5 kg, or 5 lb for lb users',
    () async {
      expect(await repo.progressionSettings(), ProgressionSettings.defaults);
      await repo.setWeightUnit(WeightUnit.lb);
      final s = await repo.progressionSettings();
      expect(s.enabled, isTrue);
      expect(s.weightStepKg, closeTo(2.26796, 1e-5));
    },
  );

  test('progression persists and validates the step', () async {
    await repo.setProgressionSettings(
      const ProgressionSettings(enabled: false, weightStepKg: 5),
    );
    final s = await repo.progressionSettings();
    expect(s.enabled, isFalse);
    expect(s.weightStepKg, 5);
    expect(await repo.watchProgressionSettings().first, s);
    for (final bad in [0.0, -1.0, 20.5]) {
      expect(
        () => repo.setProgressionSettings(
          ProgressionSettings(enabled: true, weightStepKg: bad),
        ),
        throwsArgumentError,
      );
    }
    await repo.setProgressionSettings(
      const ProgressionSettings(enabled: true, weightStepKg: 20),
    );
    expect((await repo.progressionSettings()).weightStepKg, 20);
  });

  test(
    'setSeconds defaults to 30, persists and rejects out of range',
    () async {
      expect(await repo.setSeconds(), 30);
      await repo.setSetSeconds(45);
      expect(await repo.setSeconds(), 45);
      expect(await repo.watchSetSeconds().first, 45);
      for (final bad in [4, 301, 0, -5]) {
        expect(() => repo.setSetSeconds(bad), throwsArgumentError);
      }
      await repo.setSetSeconds(5);
      await repo.setSetSeconds(300);
      expect(await repo.setSeconds(), 300);
    },
  );

  test('rest sound is off by default and persists', () async {
    expect(await repo.restSoundEnabled(), isFalse);
    final seen = expectLater(
      repo.watchRestSoundEnabled(),
      emitsInOrder([false, true]),
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await repo.setRestSoundEnabled(true);
    await seen;
    expect(await repo.restSoundEnabled(), isTrue);
    await repo.setRestSoundEnabled(false);
    expect(await repo.restSoundEnabled(), isFalse);
  });

  test('plate config defaults per unit, persists per unit, rejects junk', () async {
    expect(
      await repo.plateConfig(WeightUnit.kg),
      PlateConfig.defaults(WeightUnit.kg),
    );
    expect((await repo.plateConfig(WeightUnit.lb)).barWeight, 45);
    final c = PlateConfig.defaults(
      WeightUnit.kg,
    ).copyWith(barWeight: 15, inventory: {25.0: 2, 1.25: 1});
    await repo.setPlateConfig(WeightUnit.kg, c);
    expect(await repo.plateConfig(WeightUnit.kg), c);
    expect((await repo.plateConfig(WeightUnit.lb)).barWeight, 45);
    expect(
      () => repo.setPlateConfig(WeightUnit.kg, c.copyWith(barWeight: 0)),
      throwsArgumentError,
    );
  });

  test('setPlateConfig rejects non-finite, tiny and oversized values', () async {
    final base = PlateConfig.defaults(WeightUnit.kg);
    for (final bad in [
      base.copyWith(barWeight: double.nan),
      base.copyWith(ezBarWeight: double.infinity),
      base.copyWith(inventory: {double.nan: 1}),
      base.copyWith(inventory: {0.004: 1}),
      base.copyWith(inventory: {5: 11}),
      base.copyWith(inventory: {5: 0}),
    ]) {
      expect(() => repo.setPlateConfig(WeightUnit.kg, bad), throwsArgumentError);
    }
  });
}
