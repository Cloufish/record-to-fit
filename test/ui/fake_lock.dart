import 'package:record_to_fit/platform/workout_lock.dart';

/// Fake screen pinning: `pinningWorks` false mimics App pinning being off.
class FakeLockTask implements LockTaskPlatform {
  FakeLockTask({this.pinningWorks = true});
  bool pinningWorks;
  bool locked = false;
  final calls = <String>[];

  @override
  Future<void> start() async {
    calls.add('start');
    locked = pinningWorks;
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
    locked = false;
  }

  @override
  Future<bool> isLocked() async => locked;

  @override
  Future<void> openPinningSettings() async => calls.add('settings');
}

class FakeAuth implements Authenticator {
  FakeAuth([this.result = true]);
  bool result;
  int asked = 0;

  @override
  Future<bool> authenticate(String reason) async {
    asked++;
    return result;
  }
}
