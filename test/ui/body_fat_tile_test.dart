import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/body_profile_migration.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/measurement_repo.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/domain/body_fat.dart';
import 'package:record_to_fit/ui/progress/measurements_screen.dart';
import 'package:record_to_fit/ui/settings/settings_screen.dart';

void main() {
  late AppDatabase db;

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 5; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await t.pump();
    }
  }

  Future<void> pump(WidgetTester t, Widget home) async {
    db = AppDatabase.forTesting();
    await t.runAsync(() => migrateBodyProfile(db));
    await t.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(home: home),
      ),
    );
    await settle(t);
  }

  Future<void> tearDownScreen(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  }

  testWidgets('measurements shows a derived body fat row', (t) async {
    await pump(t, const MeasurementsScreen());
    expect(find.text('Set up your body profile in Settings'), findsOneWidget);

    final container = ProviderScope.containerOf(
      t.element(find.byType(MeasurementsScreen)),
    );
    final roles = (await t.runAsync(
      container.read(settingsRepoProvider).measurementRoles,
    ))!;
    await t.runAsync(() async {
      final repo = MeasurementRepo(db);
      await repo.recordMany({
        roles.waist!: 86,
        roles.neck!: 38,
      }, DateTime(2026, 5, 1));
    });
    await settle(t);
    await t.runAsync(
      () => container
          .read(settingsRepoProvider)
          .setBodyProfile(sex: Sex.male, heightCm: 178),
    );
    await settle(t);
    final expected = navyBodyFat(
      sex: Sex.male,
      heightCm: 178,
      waistCm: 86,
      neckCm: 38,
    )!;
    expect(find.text('Body fat (est.)'), findsOneWidget);
    expect(find.text('${expected.toStringAsFixed(1)} %'), findsOneWidget);
    await tearDownScreen(t);
  });

  testWidgets('settings has a Body profile tile that opens the screen', (
    t,
  ) async {
    await pump(t, const SettingsScreen());
    await t.scrollUntilVisible(
      find.byKey(const Key('body-profile')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.tap(find.byKey(const Key('body-profile')));
    await settle(t);
    expect(find.text('Height (cm)'), findsOneWidget);
    await tearDownScreen(t);
  });
}
