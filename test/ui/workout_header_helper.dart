import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The workout screen shows the current exercise's name on one line and its
/// progress ("Set 2 of 3", "All 3 sets done") on the next.
void expectWorkoutHeader(String name, String progress) {
  final nameText = find.byKey(const Key('exercise-name'));
  final progressText = find.byKey(const Key('set-header'));
  expect(nameText, findsOneWidget);
  expect(progressText, findsOneWidget);
  expect((nameText.evaluate().single.widget as Text).data, name);
  expect((progressText.evaluate().single.widget as Text).data, progress);
}
