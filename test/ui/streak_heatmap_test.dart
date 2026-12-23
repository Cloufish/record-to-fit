import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/domain/heatmap.dart';
import 'package:record_to_fit/domain/streak.dart';
import 'package:record_to_fit/ui/progress/streak_heatmap.dart';

void main() {
  testWidgets('shows the stats, outlines today and explains a day on tap', (
    tester,
  ) async {
    final today = DateTime(2026, 12, 23);
    final heat = buildHeatmap(
      setsPerDay: {
        DateTime(2026, 12, 14): 10,
        DateTime(2026, 12, 16): 20,
        DateTime(2026, 12, 23): 31,
      },
      today: today,
      firstWorkout: DateTime(2026, 12, 14),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          heatmapProvider.overrideWith((ref) => Stream.value(heat)),
          streakProvider.overrideWith(
            (ref) => Stream.value(
              const StreakResult(
                streak: 2,
                atRisk: false,
                marks: {},
                longest: 7,
              ),
            ),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: StreakHeatmap())),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    String richText(String start) => tester
        .widgetList<RichText>(find.byType(RichText))
        .map((r) => r.text.toPlainText())
        .firstWhere((t) => t.startsWith(start));
    expect(richText('Average'), 'Average: 20 sets/day');
    expect(richText('Days trained'), 'Days trained: 30%');
    expect(richText('Longest streak'), 'Longest streak: 7 workouts');
    expect(richText('Current streak'), 'Current streak: 2 workouts');
    expect(find.text('Consistency'), findsOneWidget);

    final todayCell = tester.widget<Container>(
      find.byKey(ValueKey('heat-$today')),
    );
    expect((todayCell.decoration! as BoxDecoration).border, isNotNull);
    final other = tester.widget<Container>(
      find.byKey(ValueKey('heat-${DateTime(2026, 12, 16)}')),
    );
    expect((other.decoration! as BoxDecoration).border, isNull);

    await tester.tap(find.byKey(ValueKey('heat-${DateTime(2026, 12, 16)}')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Wed 16 Dec: 20 sets'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });
}
