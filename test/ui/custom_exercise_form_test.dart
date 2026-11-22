import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/ui/library/custom_exercise_form.dart';

void main() {
  testWidgets('a failing save shows a message and re-enables Save', (t) async {
    final db = AppDatabase.forTesting();
    await t.runAsync(db.close); // every write now throws
    await t.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: CustomExerciseForm()),
      ),
    );
    await t.enterText(find.byType(TextFormField).first, 'My lift');
    await t.tap(find.text('Chest').first);
    await t.pump();
    await t.tap(find.text('Save'));
    for (var i = 0; i < 4; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await t.pump();
    }

    expect(find.textContaining("Couldn't save the exercise"), findsOneWidget);
    final save = t.widget<TextButton>(find.widgetWithText(TextButton, 'Save'));
    expect(save.onPressed, isNotNull);
    expect(find.byType(CustomExerciseForm), findsOneWidget);
  });
}
