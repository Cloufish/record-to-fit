import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

/// Screen pinning (Activity.startLockTask) behind a fakeable interface.
abstract interface class LockTaskPlatform {
  Future<void> start();
  Future<void> stop();

  /// Whether the system currently has this task pinned.
  Future<bool> isLocked();

  /// Opens the system page where App pinning is turned on.
  Future<void> openPinningSettings();
}

class ChannelLockTaskPlatform implements LockTaskPlatform {
  const ChannelLockTaskPlatform();

  static const _channel = MethodChannel('record_to_fit/lock_task');

  @override
  Future<void> start() => _channel.invokeMethod<void>('start');

  @override
  Future<void> stop() => _channel.invokeMethod<void>('stop');

  @override
  Future<bool> isLocked() async =>
      await _channel.invokeMethod<bool>('isLocked') ?? false;

  @override
  Future<void> openPinningSettings() =>
      _channel.invokeMethod<void>('openPinningSettings');
}

final lockTaskPlatformProvider = Provider<LockTaskPlatform>(
  (ref) => const ChannelLockTaskPlatform(),
);

/// Asks the owner to prove who they are (biometrics, falling back to the
/// device PIN / pattern / password).
abstract interface class Authenticator {
  /// False when the check failed, was cancelled or is unavailable.
  Future<bool> authenticate(String reason);
}

class LocalAuthAuthenticator implements Authenticator {
  const LocalAuthAuthenticator();

  @override
  Future<bool> authenticate(String reason) async {
    try {
      return await LocalAuthentication().authenticate(
        localizedReason: reason,
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      return false;
    }
  }
}

final authenticatorProvider = Provider<Authenticator>(
  (ref) => const LocalAuthAuthenticator(),
);

/// How long to wait after asking for a pin before checking it took hold
/// (the system may show a confirmation first). Zero in tests.
final lockSettleDelayProvider = Provider<Duration>(
  (ref) => const Duration(milliseconds: 1500),
);

/// Whether the phone is currently pinned to the app.
final workoutLockProvider = NotifierProvider<WorkoutLock, bool>(
  WorkoutLock.new,
);

class WorkoutLock extends Notifier<bool> with WidgetsBindingObserver {
  bool _repinOnResume = false;
  int? _autoLockedWorkout;

  LockTaskPlatform get _platform => ref.read(lockTaskPlatformProvider);

  @override
  bool build() {
    WidgetsBinding.instance.addObserver(this);
    ref.onDispose(() => WidgetsBinding.instance.removeObserver(this));
    return false;
  }

  /// Pins the app; true when the system really pinned it.
  Future<bool> lock() async {
    _repinOnResume = false;
    try {
      await _platform.start();
      state = true;
      final settle = ref.read(lockSettleDelayProvider);
      if (settle > Duration.zero) await Future<void>.delayed(settle);
      state = await _platform.isLocked();
    } catch (_) {
      state = false;
    }
    return state;
  }

  /// Locks once per workout, so unlocking mid-workout is not undone when the
  /// owner returns to the screen.
  Future<bool> autoLockFor(int workoutId) async {
    if (_autoLockedWorkout == workoutId) return state;
    _autoLockedWorkout = workoutId;
    return lock();
  }

  /// True when nothing is pinned or the owner proves who they are.
  Future<bool> confirm(String reason) async {
    if (!state) return true;
    return ref.read(authenticatorProvider).authenticate(reason);
  }

  /// Authenticates, then unpins. False (still pinned) when auth fails.
  Future<bool> unlock() async {
    if (!await confirm('Unlock Record to Fit')) return false;
    await release();
    return true;
  }

  /// Unpins without asking (workout over, or already authenticated).
  Future<void> release() async {
    _repinOnResume = false;
    try {
      await _platform.stop();
    } catch (_) {}
    state = false;
  }

  /// Runs [action] (which leaves the app) with the pin lifted. The pin comes
  /// back when the app next resumes, or at once if [action] returns false.
  Future<bool> runUnpinned(Future<bool> Function() action) async {
    if (!state) return action();
    if (!await confirm('Unlock to leave the app')) return false;
    await release();
    final ok = await action();
    if (ok) {
      _repinOnResume = true;
    } else {
      await lock();
    }
    return ok;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (_repinOnResume) {
      unawaited(lock());
    } else {
      unawaited(_sync());
    }
  }

  /// The system may unpin behind our back (its own gesture and password).
  Future<void> _sync() async {
    try {
      state = await _platform.isLocked();
    } catch (_) {}
  }
}
