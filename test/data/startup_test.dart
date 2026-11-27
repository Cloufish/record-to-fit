import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/startup.dart';

void main() {
  test('bestEffort swallows a failing step and runs a good one', () async {
    await bestEffort(() async => throw StateError('boom'));
    var ran = false;
    await bestEffort(() async => ran = true);
    expect(ran, isTrue);
  });
}
