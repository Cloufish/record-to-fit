import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/platform/rest_end_alert.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('record_to_fit/rest_alert');
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (c) async {
          calls.add(c);
          return null;
        });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('payload carries sound: false by default', () async {
    await ChannelRestEndAlert().fire();
    expect(calls.single.method, 'restEndAlert');
    expect(calls.single.arguments, {'sound': false});
  });

  test('payload carries sound: true when the setting is on', () async {
    await ChannelRestEndAlert(soundEnabled: () async => true).fire();
    expect(calls.single.arguments, {'sound': true});
  });

  test('a failing setting read falls back to silent, still buzzes', () async {
    await ChannelRestEndAlert(soundEnabled: () async => throw StateError('x'))
        .fire();
    expect(calls.single.arguments, {'sound': false});
  });
}
