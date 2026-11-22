import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/platform/notifications.dart';
import 'package:record_to_fit/platform/permissions.dart';
import 'package:record_to_fit/platform/reminder_scheduler.dart';
import 'package:record_to_fit/ui/settings/reminder_settings_section.dart';

class _Port implements NotificationsPort {
  _Port({this.exact = true});

  final bool exact;

  @override
  Future<List<int>> pendingIds() async => [];

  @override
  Future<void> cancel(int id) async {}

  @override
  Future<void> schedule(
    int id,
    DateTime at,
    String title,
    String body, {
    required String channelId,
    required bool exact,
    String? payload,
  }) async {}

  @override
  Future<bool> canScheduleExact() async => exact;

  @override
  Future<String> localTimezone() async => 'UTC';
}

class _Checker implements PermissionChecker {
  _Checker({required this.notifications});

  final bool notifications;

  @override
  Future<Map<PermissionItem, bool>> checkAll() async => {
    for (final p in PermissionItem.values)
      p: p == PermissionItem.notifications ? notifications : true,
  };

  @override
  Future<void> request(PermissionItem item) async {}

  @override
  Future<void> acknowledgeColorOs() async {}
}

void main() {
  late AppDatabase db;
  late SettingsRepo repo;

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 4; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await t.pump();
    }
  }

  Future<void> pumpSection(
    WidgetTester t, {
    bool exact = true,
    bool notifications = true,
  }) async {
    db = AppDatabase.forTesting();
    repo = SettingsRepo(db);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          notificationsPortProvider.overrideWithValue(_Port(exact: exact)),
          permissionCheckerProvider.overrideWithValue(
            _Checker(notifications: notifications),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: ReminderSettingsSection()),
          ),
        ),
      ),
    );
    await settle(t);
  }

  Future<void> tearDownScreen(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  }

  Future<void> pick(
    WidgetTester t,
    int index,
    String hour,
    String minute,
  ) async {
    await t.tap(find.byKey(Key('reminder-time-$index')));
    await t.pumpAndSettle();
    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), hour);
    await t.enterText(fields.at(1), minute);
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    await settle(t);
  }

  testWidgets('picking 06:30 shows the quiet-hours error and saves nothing', (
    t,
  ) async {
    await pumpSection(t);
    expect(find.text('11:00'), findsOneWidget);
    await pick(t, 0, '6', '30');
    expect(
      find.text("Reminders can't be set between 22:00 and 07:00"),
      findsOneWidget,
    );
    expect(await t.runAsync(repo.reminderSettings), ReminderSettings.defaults);
    await tearDownScreen(t);
  });

  testWidgets('picking 22:15 is rejected too', (t) async {
    await pumpSection(t);
    await pick(t, 2, '22', '15');
    expect(
      find.text("Reminders can't be set between 22:00 and 07:00"),
      findsOneWidget,
    );
    expect(await t.runAsync(repo.reminderSettings), ReminderSettings.defaults);
    await tearDownScreen(t);
  });

  testWidgets('out of order times show an error and are not saved', (t) async {
    await pumpSection(t);
    await pick(t, 0, '16', '00');
    expect(find.text('Times must be in order'), findsOneWidget);
    expect(await t.runAsync(repo.reminderSettings), ReminderSettings.defaults);
    await tearDownScreen(t);
  });

  testWidgets('a valid time saves and clears the error', (t) async {
    await pumpSection(t);
    await pick(t, 0, '6', '30');
    await pick(t, 0, '9', '45');
    expect(find.byKey(const Key('reminders-error')), findsNothing);
    expect(find.text('09:45'), findsOneWidget);
    expect((await t.runAsync(repo.reminderSettings))!.minutesOfDay, [
      585,
      900,
      1080,
    ]);
    await tearDownScreen(t);
  });

  testWidgets('the switch turns reminders off and hides the times', (t) async {
    await pumpSection(t);
    await t.tap(find.byKey(const Key('reminders-enabled')));
    await settle(t);
    expect((await t.runAsync(repo.reminderSettings))!.enabled, isFalse);
    expect(find.byKey(const Key('reminder-time-0')), findsNothing);
    await tearDownScreen(t);
  });

  testWidgets('warns with a Fix button when exact alarms are unavailable', (
    t,
  ) async {
    await pumpSection(t, exact: false);
    expect(find.byKey(const Key('reminders-exact-warning')), findsOneWidget);
    expect(find.text('Fix'), findsOneWidget);
    await tearDownScreen(t);
  });

  testWidgets('no warning when exact alarms are allowed', (t) async {
    await pumpSection(t);
    expect(find.byKey(const Key('reminders-exact-warning')), findsNothing);
    await tearDownScreen(t);
  });

  testWidgets('warns with a Fix button when notifications are not granted', (
    t,
  ) async {
    await pumpSection(t, notifications: false);
    expect(
      find.byKey(const Key('reminders-notifications-warning')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('reminders-notifications-fix')),
      findsOneWidget,
    );
    await tearDownScreen(t);
  });

  testWidgets('no notification warning when granted', (t) async {
    await pumpSection(t);
    expect(
      find.byKey(const Key('reminders-notifications-warning')),
      findsNothing,
    );
    await tearDownScreen(t);
  });
}
