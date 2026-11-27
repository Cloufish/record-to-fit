import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/domain/duration_format.dart';

void main() {
  test('formatDuration', () {
    expect(formatDuration(0), '0 s');
    expect(formatDuration(45), '45 s');
    expect(formatDuration(59), '59 s');
    expect(formatDuration(60), '1:00');
    expect(formatDuration(605), '10:05');
    expect(formatDuration(3599), '59:59');
    expect(formatDuration(3600), '1:00:00');
    expect(formatDuration(3725), '1:02:05');
  });
}
