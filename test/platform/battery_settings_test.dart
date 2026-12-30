import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/platform/battery_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('record_to_fit/battery');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <String>[];
  Object? reply;

  setUp(() {
    calls.clear();
    reply = null;
    messenger.setMockMethodCallHandler(channel, (c) async {
      calls.add(c.method);
      return reply;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('reads the status from Android', () async {
    reply = true;
    expect(await const BatterySettings().isUnrestricted(), isTrue);
    reply = false;
    expect(await const BatterySettings().isUnrestricted(), isFalse);
    expect(calls, ['isUnrestricted', 'isUnrestricted']);
  });

  test('opens the settings page', () async {
    await const BatterySettings().open();
    expect(calls, ['openSettings']);
  });

  test('the manifest stays within Google Play permission rules', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(manifest, isNot(contains('REQUEST_IGNORE_BATTERY_OPTIMIZATIONS')));
    expect(manifest, isNot(contains('permission.USE_EXACT_ALARM')));
    // Needed on every version now, so without a maxSdkVersion.
    expect(
      manifest,
      contains(
        '<uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM"/>',
      ),
    );
  });
}
