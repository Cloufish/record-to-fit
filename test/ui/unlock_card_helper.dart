import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Waits (with [settle] steps) for the achievements unlock card that the first
/// finished workout shows, then dismisses it.
Future<void> dismissUnlockCard(
  WidgetTester t,
  Future<void> Function(WidgetTester) settle,
) async {
  final card = find.byKey(const Key('achievement-unlock-card'));
  for (var i = 0; i < 20 && card.evaluate().isEmpty; i++) {
    await settle(t);
  }
  expect(card, findsOneWidget);
  await t.tap(find.text('Nice'));
  await settle(t);
}
