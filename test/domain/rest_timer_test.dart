import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/domain/rest_timer.dart';

void main() {
  test('remaining time follows wall clock after a jump', () {
    var now = DateTime(2026, 11, 22, 10);
    final t = RestTimer(clock: () => now)..start(const Duration(seconds: 90));
    now = now.add(const Duration(seconds: 60)); // app was frozen in background
    expect(t.remaining, const Duration(seconds: 30));
    now = now.add(const Duration(seconds: 45));
    expect(t.remaining, Duration.zero);
    expect(t.isRunning, isFalse);
  });

  test('pause freezes, +30s extends', () {
    var now = DateTime(2026, 11, 22, 10);
    final t = RestTimer(clock: () => now)..start(const Duration(seconds: 60));
    now = now.add(const Duration(seconds: 10));
    t.pause();
    now = now.add(const Duration(minutes: 5));
    expect(t.remaining, const Duration(seconds: 50));
    expect(t.isPaused, isTrue);
    expect(t.endsAt, isNull);
    t.resume();
    t.addSeconds(30);
    expect(t.remaining, const Duration(seconds: 80));
    expect(t.endsAt, now.add(const Duration(seconds: 80)));
  });

  test('addSeconds while paused extends the frozen remaining', () {
    var now = DateTime(2026, 11, 22, 10);
    final t = RestTimer(clock: () => now)..start(const Duration(seconds: 60));
    t.pause();
    t.addSeconds(30);
    expect(t.remaining, const Duration(seconds: 90));
    expect(t.isPaused, isTrue);
  });

  test('secondsLeft counts down one at a time despite late or early ticks', () {
    var now = DateTime(2026, 11, 22, 10);
    final start = now;
    final t = RestTimer(clock: () => now)..start(const Duration(seconds: 3));
    final shown = [t.secondsLeft];
    for (final ms in [998, 2004, 2999]) {
      now = start.add(Duration(milliseconds: ms));
      shown.add(t.secondsLeft);
    }
    expect(shown, [3, 2, 1, 0]);
    now = start.add(const Duration(minutes: 5));
    expect(t.secondsLeft, 0);
  });

  test('cancel stops and clears', () {
    var now = DateTime(2026, 11, 22, 10);
    final t = RestTimer(clock: () => now)..start(const Duration(seconds: 60));
    t.cancel();
    expect(t.isRunning, isFalse);
    expect(t.isPaused, isFalse);
    expect(t.remaining, Duration.zero);
    expect(t.endsAt, isNull);
  });

  test('addSeconds on an expired timer extends from now', () {
    var now = DateTime(2026, 11, 22, 10);
    final t = RestTimer(clock: () => now)..start(const Duration(seconds: 60));
    now = now.add(const Duration(minutes: 5));
    expect(t.remaining, Duration.zero);
    t.addSeconds(30);
    expect(t.remaining, const Duration(seconds: 30));
    expect(t.endsAt, now.add(const Duration(seconds: 30)));
    expect(t.isRunning, isTrue);
  });

  test('idle timer has zero remaining; addSeconds is a no-op', () {
    final t = RestTimer(clock: () => DateTime(2026));
    expect(t.remaining, Duration.zero);
    t.addSeconds(30);
    expect(t.isRunning, isFalse);
  });
}
