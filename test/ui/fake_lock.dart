import 'package:record_to_fit/platform/workout_lock.dart';

/// Fake screen pinning: `pinningWorks` false mimics App pinning being off.
class FakeLockTask implements LockTaskPlatform {
  FakeLockTask({this.pinningWorks = true});
  bool pinningWorks;
  bool locked = false;
  final calls = <String>[];

  /// Pin confirmation that takes a while: isLocked turns true after this many
  /// checks (null = immediately after start()).
  int? confirmAfterChecks;
  int _checks = 0;
  bool _pending = false;

  @override
  Future<void> start() async {
    calls.add('start');
    if (confirmAfterChecks != null) {
      _pending = true;
      _checks = 0;
    } else {
      locked = pinningWorks;
    }
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
    locked = false;
  }

  @override
  Future<bool> isLocked() async {
    if (_pending && ++_checks > confirmAfterChecks!) {
      _pending = false;
      locked = pinningWorks;
    }
    return locked;
  }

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
