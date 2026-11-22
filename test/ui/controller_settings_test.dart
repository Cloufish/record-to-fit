import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/domain/controller_actions.dart';
import 'package:record_to_fit/ui/settings/controller_settings_screen.dart';

void main() {
  late AppDatabase db;

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 4; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await t.pump();
    }
  }

  Future<void> pumpScreen(WidgetTester t) async {
    db = AppDatabase.forTesting();
    await t.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: ControllerSettingsScreen()),
      ),
    );
    await settle(t);
  }

  Future<void> tearDownScreen(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  }

  SettingsRepoReader repoOf(WidgetTester t) =>
      () => ProviderScope.containerOf(
        t.element(find.byType(ControllerSettingsScreen)),
      ).read(settingsRepoProvider).controllerMapping();

  testWidgets('learn a button', (t) async {
    await pumpScreen(t);
    final read = repoOf(t);

    await t.tap(find.text('Complete set'));
    await t.pump();
    expect(find.textContaining('Press a button'), findsOneWidget);
    await t.sendKeyDownEvent(LogicalKeyboardKey.keyX);
    await t.sendKeyUpEvent(LogicalKeyboardKey.keyX);
    await settle(t);

    final m = await t.runAsync(read);
    expect(
      m!.keys[ControllerAction.completeSet],
      LogicalKeyboardKey.keyX.keyId,
    );
    expect(find.textContaining('Press a button'), findsNothing);
    expect(find.text('X'), findsOneWidget);
    await tearDownScreen(t);
  });

  testWidgets('learning a taken key moves it from the other action', (t) async {
    await pumpScreen(t);
    final read = repoOf(t);

    await t.tap(find.text('Skip rest'));
    await t.pump();
    await t.sendKeyDownEvent(LogicalKeyboardKey.gameButtonA);
    await t.sendKeyUpEvent(LogicalKeyboardKey.gameButtonA);
    await settle(t);

    final m = (await t.runAsync(read))!;
    expect(
      m.keys[ControllerAction.skipRest],
      LogicalKeyboardKey.gameButtonA.keyId,
    );
    expect(m.keys.containsKey(ControllerAction.completeSet), isFalse);
    await tearDownScreen(t);
  });

  testWidgets('clearing a button unbinds it', (t) async {
    await pumpScreen(t);
    final read = repoOf(t);

    await t.tap(find.byKey(const Key('clear-completeSet')));
    await settle(t);
    final m = (await t.runAsync(read))!;
    expect(m.keys.containsKey(ControllerAction.completeSet), isFalse);
    await tearDownScreen(t);
  });
}

typedef SettingsRepoReader = Future<ControllerMapping> Function();
