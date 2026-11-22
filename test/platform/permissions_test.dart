import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/platform/permissions.dart';
import 'package:record_to_fit/ui/workout/permission_checklist_screen.dart';

class FakeChecker implements PermissionChecker {
  FakeChecker(this.state);
  Map<PermissionItem, bool> state;
  final requested = <PermissionItem>[];
  final acked = <bool>[];

  @override
  Future<Map<PermissionItem, bool>> checkAll() async => Map.of(state);

  @override
  Future<void> request(PermissionItem item) async {
    requested.add(item);
    if (item != PermissionItem.colorOsBackground) state[item] = true;
  }

  @override
  Future<void> acknowledgeColorOs() async {
    acked.add(true);
    state[PermissionItem.colorOsBackground] = true;
  }
}

void main() {
  test('checklist requires notifications, exact alarm, battery, coloros ack', () {
    expect(allRequiredGranted({for (final p in PermissionItem.values) p: true}),
        isTrue);
    expect(
      allRequiredGranted({
        for (final p in PermissionItem.values)
          p: p != PermissionItem.batteryOptimization,
      }),
      isFalse,
    );
    expect(allRequiredGranted({}), isFalse);
  });

  Future<FakeChecker> pump(WidgetTester tester, FakeChecker fake) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [permissionCheckerProvider.overrideWithValue(fake)],
        child: const MaterialApp(home: PermissionChecklistScreen()),
      ),
    );
    await tester.pumpAndSettle();
    return fake;
  }

  testWidgets('shows one row per item; Fix requests and refreshes', (
    tester,
  ) async {
    final fake = await pump(tester, FakeChecker({
      PermissionItem.notifications: true,
      PermissionItem.exactAlarm: false,
      PermissionItem.batteryOptimization: false,
      PermissionItem.colorOsBackground: false,
    }));
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('Exact alarms'), findsOneWidget);
    expect(find.text('Battery optimisation'), findsOneWidget);
    expect(find.text('ColorOS background activity'), findsOneWidget);
    expect(find.text('Fix'), findsNWidgets(3)); // exact, battery, coloros
    expect(find.textContaining('allow background activity'), findsOneWidget);

    await tester.tap(find.text('Fix').first);
    await tester.pumpAndSettle();
    expect(fake.requested, [PermissionItem.exactAlarm]);
    expect(find.text('Fix'), findsNWidgets(2));
  });

  testWidgets("'I've done this' acknowledges ColorOS step", (tester) async {
    final fake = await pump(tester, FakeChecker({
      PermissionItem.notifications: true,
      PermissionItem.exactAlarm: true,
      PermissionItem.batteryOptimization: true,
      PermissionItem.colorOsBackground: false,
    }));
    await tester.tap(find.text("I've done this"));
    await tester.pumpAndSettle();
    expect(fake.acked, [true]);
    expect(find.text("I've done this"), findsNothing);
  });
}
