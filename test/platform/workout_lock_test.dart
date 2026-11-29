import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/platform/workout_lock.dart';

import '../ui/fake_lock.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeLockTask task;
  late FakeAuth auth;
  late ProviderContainer c;

  setUp(() {
    task = FakeLockTask();
    auth = FakeAuth();
    c = ProviderContainer(
      overrides: [
        lockTaskPlatformProvider.overrideWithValue(task),
        authenticatorProvider.overrideWithValue(auth),
        lockSettleDelayProvider.overrideWithValue(Duration.zero),
      ],
    );
    addTearDown(c.dispose);
  });

  WorkoutLock lock() => c.read(workoutLockProvider.notifier);
  bool locked() => c.read(workoutLockProvider);

  test('lock pins and reports it', () async {
    expect(await lock().lock(), isTrue);
    expect(locked(), isTrue);
    expect(task.calls, ['start']);
  });

  test('lock reports false when the system did not pin', () async {
    task.pinningWorks = false;
    expect(await lock().lock(), isFalse);
    expect(locked(), isFalse);
  });

  test('autoLockFor locks once per workout', () async {
    await lock().autoLockFor(7);
    await lock().release();
    await lock().autoLockFor(7);
    expect(task.calls, ['start', 'stop']);
    await lock().autoLockFor(8);
    expect(locked(), isTrue);
  });

  test('unlock with failed auth stays locked', () async {
    await lock().lock();
    auth.result = false;
    expect(await lock().unlock(), isFalse);
    expect(locked(), isTrue);
    expect(task.calls, ['start']);
  });

  test('unlock with good auth unpins', () async {
    await lock().lock();
    expect(await lock().unlock(), isTrue);
    expect(locked(), isFalse);
    expect(task.calls, ['start', 'stop']);
  });

  test('unlock when not locked needs no auth', () async {
    expect(await lock().unlock(), isTrue);
    expect(auth.asked, 0);
  });

  test('runUnpinned: auth, unpin, run, re-pin on resume', () async {
    await lock().lock();
    var ran = false;
    final ok = await lock().runUnpinned(() async {
      ran = true;
      expect(task.locked, isFalse);
      return true;
    });
    expect(ok, isTrue);
    expect(ran, isTrue);
    expect(locked(), isFalse);
    TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    );
    await Future<void>.delayed(Duration.zero);
    expect(locked(), isTrue);
    expect(task.calls, ['start', 'stop', 'start']);
  });

  test('runUnpinned with failed auth does not run or unpin', () async {
    await lock().lock();
    auth.result = false;
    var ran = false;
    final ok = await lock().runUnpinned(() async {
      ran = true;
      return true;
    });
    expect(ok, isFalse);
    expect(ran, isFalse);
    expect(locked(), isTrue);
  });

  test('runUnpinned re-pins at once when the action fails', () async {
    await lock().lock();
    await lock().runUnpinned(() async => false);
    expect(locked(), isTrue);
    expect(task.calls, ['start', 'stop', 'start']);
  });

  test(
    'resume without a pending re-pin does not re-lock after unlock',
    () async {
      await lock().lock();
      await lock().unlock();
      TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      );
      await Future<void>.delayed(Duration.zero);
      expect(locked(), isFalse);
      expect(task.calls, ['start', 'stop']);
    },
  );
}
