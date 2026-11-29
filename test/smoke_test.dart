import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/seed.dart';
import 'package:record_to_fit/ui/app_theme.dart';

void main() {
  testWidgets('app shell shows the five tabs and the seeded library',
      (tester) async {
    final db = AppDatabase.forTesting();
    await tester.runAsync(() => seedLibrary(
          db,
          File('test/fixtures/exercises_sample.json').readAsStringSync(),
        ));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        appDocsDirProvider.overrideWithValue(Directory.systemTemp),
      ],
      child: const ThemedApp(),
    ));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(
            const Duration(milliseconds: 50),
          ));
      await tester.pump();
    }

    final nav = find.byType(NavigationBar);
    for (final label in [
      'Workout',
      'Routines',
      'Library',
      'Progress',
      'Settings',
    ]) {
      expect(
        find.descendant(of: nav, matching: find.text(label)),
        findsOneWidget,
      );
    }
    await tester.tap(find.descendant(of: nav, matching: find.text('Library')));
    await tester.pump();
    expect(find.text('Pushups'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'zzzz');
    await tester.pump();
    expect(find.text('No exercises match'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    // Let drift flush its zero-duration stream-cancel timer.
    await tester.pump(const Duration(milliseconds: 1));
    await tester.runAsync(db.close);
  });
}
