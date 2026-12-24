import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/data/webhook_service.dart';
import 'package:record_to_fit/data/workout_repo.dart';
import 'package:record_to_fit/ui/settings/webhook_section.dart';

void main() {
  final now = DateTime(2026, 12, 24, 19);

  test('when labels', () {
    expect(webhookWhen(DateTime(2026, 12, 24, 18, 5), now), 'today 18:05');
    expect(webhookWhen(DateTime(2026, 12, 23, 7, 0), now), 'yesterday 07:00');
    expect(webhookWhen(DateTime(2026, 12, 3, 18, 42), now), '3 Dec 18:42');
  });

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await t.pump(const Duration(milliseconds: 20));
    }
  }

  testWidgets('turning on asks for an address, then a test reports back', (
    t,
  ) async {
    final db = AppDatabase.forTesting();
    final posted = <Uri>[];
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          workoutClockProvider.overrideWithValue(() => now),
          webhookServiceProvider.overrideWith(
            (ref) => WebhookService(
              WorkoutRepo(db),
              SettingsRepo(db),
              now: () => now,
              post: (url, headers, body) async {
                posted.add(url);
                return const WebhookResponse(
                  200,
                  'Hello from n8n',
                  'text/plain',
                );
              },
            ),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: WebhookSection())),
        ),
      ),
    );
    await settle(t);
    expect(find.text('Not set'), findsOneWidget);

    await t.tap(find.byKey(const Key('webhook-enabled')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('webhook-url')), 'n8n.local');
    await t.pump();
    expect(find.text('Use an http:// or https:// address'), findsOneWidget);
    expect(
      t.widget<FilledButton>(find.byKey(const Key('webhook-save'))).onPressed,
      isNull,
    );
    await t.enterText(
      find.byKey(const Key('webhook-url')),
      'https://n8n.local/webhook/gym',
    );
    await t.enterText(find.byKey(const Key('webhook-secret')), 'abc');
    await t.pump();
    await t.tap(find.byKey(const Key('webhook-save')));
    await t.pumpAndSettle();
    await settle(t);

    final s = (await t.runAsync(SettingsRepo(db).webhook))!;
    expect(s.enabled, isTrue);
    expect(s.url, 'https://n8n.local/webhook/gym');
    expect(s.secret, 'abc');
    expect(
      find.text('https://n8n.local/webhook/gym\nWith a secret'),
      findsOneWidget,
    );

    await t.tap(find.byKey(const Key('webhook-test')));
    await settle(t);
    expect(posted.single.host, 'n8n.local');
    expect(find.text('Hello from n8n'), findsOneWidget); // snackbar
    expect(find.text('Reply: Hello from n8n'), findsOneWidget);
    expect(find.text('Last delivered today 19:00'), findsOneWidget);

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  });
}
