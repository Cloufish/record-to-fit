import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/achievement_service.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/domain/achievements.dart';
import 'package:record_to_fit/ui/progress/achievements_screen.dart';
import 'package:record_to_fit/ui/library/exercise_progress_chart.dart'
    show prGold;
import 'package:record_to_fit/ui/workout/achievement_unlock_card.dart';

AchievementState _state(
  String id, {
  DateTime? earnedOn,
  double progress = 0.5,
  String label = '5/10',
  bool hidden = false,
}) => AchievementState(
  achievementById(id)!,
  AchievementResult(
    progress: progress,
    label: label,
    earnedOn: earnedOn,
    hidden: hidden,
  ),
  earnedOn,
);

Future<void> _mount(
  WidgetTester t,
  List<AchievementState> list, {
  ThemeData? theme,
  double textScale = 1,
}) async {
  t.view.physicalSize = const Size(800, 3000);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        achievementsProvider.overrideWith((ref) => Stream.value(list)),
      ],
      child: MaterialApp(
        theme: theme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const AchievementsScreen(),
      ),
    ),
  );
  await t.pump();
  await t.pump();
}

Icon _icon(WidgetTester t, String id) => t.widget<Icon>(
  find.descendant(of: find.byKey(Key('ach-$id')), matching: find.byType(Icon)),
);

void main() {
  testWidgets('earned shows date and tier colour, locked shows progress', (
    t,
  ) async {
    await _mount(t, [
      _state('workouts_25', earnedOn: DateTime(2026, 11, 3), progress: 1),
      _state('workouts_100', progress: 0.64, label: '64/100'),
      _state('streak_5', earnedOn: DateTime(2026, 10, 1), progress: 1),
    ]);
    expect(find.text('2026-11-03'), findsOneWidget);
    expect(find.text('64/100'), findsOneWidget);
    // Earned: no progress label; locked: no date.
    expect(find.byKey(const Key('ach-progress-workouts_25')), findsNothing);
    expect(find.byKey(const Key('ach-date-workouts_100')), findsNothing);
    expect(find.textContaining(' %'), findsNothing);
    expect(_icon(t, 'workouts_25').color, const Color(0xFFCD7F32)); // bronze
    expect(_icon(t, 'streak_5').color, isNot(const Color(0xFFCD7F32)));
    expect(_icon(t, 'workouts_100').color, isNot(const Color(0xFFCD7F32)));
    expect(find.text('Consistency · 2 / 3'), findsOneWidget);
  });

  testWidgets('hidden body-weight item shows the hint, not progress', (
    t,
  ) async {
    await _mount(t, [
      _state('bw_bench', hidden: true, progress: 0, label: '0 %'),
    ]);
    expect(find.text('Log your body weight to unlock'), findsOneWidget);
    expect(find.text('0 %'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('tier colours hold in light, dark and black modes', (t) async {
    final black = ThemeData.dark().copyWith(
      scaffoldBackgroundColor: Colors.black,
    );
    for (final theme in [ThemeData.light(), ThemeData.dark(), black]) {
      await _mount(t, [
        _state('workouts_25', earnedOn: DateTime(2026, 11, 3)),
        _state('workouts_100', earnedOn: DateTime(2026, 11, 4)),
        _state('workouts_250', earnedOn: DateTime(2026, 11, 5)),
      ], theme: theme);
      expect(_icon(t, 'workouts_25').color, const Color(0xFFCD7F32));
      expect(_icon(t, 'workouts_100').color, const Color(0xFFA8A9AD));
      expect(_icon(t, 'workouts_250').color, prGold);
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('tiles do not overflow at text scale 1.5', (t) async {
    await _mount(t, [
      _state('workouts_25', earnedOn: DateTime(2026, 11, 3)),
      _state('workouts_100', progress: 0.64, label: '64/100'),
      _state('bw_bench', hidden: true, progress: 0, label: '0 %'),
      _state('whole_body_week'),
    ], textScale: 1.5);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('unlock card lists every new achievement', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => TextButton(
            onPressed: () => showAchievementUnlockCard(ctx, [
              achievementById('workouts_1')!,
              achievementById('workouts_25')!,
            ]),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await t.tap(find.text('go'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('achievement-unlock-card')), findsOneWidget);
    expect(find.text('🏆 2 achievements unlocked'), findsOneWidget);
    expect(find.byKey(const Key('unlock-workouts_1')), findsOneWidget);
    expect(find.byKey(const Key('unlock-workouts_25')), findsOneWidget);
    await t.tap(find.text('Nice'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('achievement-unlock-card')), findsNothing);
  });

  testWidgets('unlock card shows nothing for an empty list', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => TextButton(
            onPressed: () => showAchievementUnlockCard(ctx, const []),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await t.tap(find.text('go'));
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });
}
