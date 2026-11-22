import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/platform/notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'a failing timezone lookup falls back to UTC instead of throwing',
    () async {
      tzdata.initializeTimeZones();
      // No platform channel in unit tests: the lookup throws.
      expect(await setLocalZoneOrUtc(), 'UTC');
      expect(tz.local, tz.UTC);
    },
  );

  test('reserved notification ids do not overlap', () {
    expect(workoutServiceNotificationId, isNot(restAlarmNotificationId));
    expect(
      workoutServiceNotificationId >= reminderIdStart &&
          workoutServiceNotificationId < reminderIdEnd,
      isFalse,
    );
  });
}
