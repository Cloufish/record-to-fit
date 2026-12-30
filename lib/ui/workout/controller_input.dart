import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/controller_actions.dart';
import '../../domain/workout_session.dart';
import 'rest_controller.dart';
import 'set_timer_controller.dart';

/// The saved controller button mapping.
final controllerMappingProvider = StreamProvider<ControllerMapping>(
  (ref) => ref.watch(settingsRepoProvider).watchControllerMapping(),
);

/// Lets a hardware controller drive the workout screen it wraps. Presses go
/// through the same code paths as the on-screen buttons.
///
/// [onCompleteSet] logs the set exactly as Done would and returns the
/// message to show (null when it already said something, e.g. an error).
class ControllerInput extends ConsumerStatefulWidget {
  const ControllerInput({
    super.key,
    required this.onCompleteSet,
    required this.child,
  });

  final Future<String?> Function() onCompleteSet;
  final Widget child;

  @override
  ConsumerState<ControllerInput> createState() => _ControllerInputState();
}

class _ControllerInputState extends ConsumerState<ControllerInput> {
  static const _undoWindow = Duration(seconds: 3);

  late final ControllerPressFilter _filter;
  DateTime? _undoArmedAt;

  /// The set the undo prompt was shown for; confirming needs it to still be
  /// the latest one.
  int? _undoArmedSetId;

  DateTime _now() => ref.read(workoutClockProvider)();

  @override
  void initState() {
    super.initState();
    _filter = ControllerPressFilter(now: _now);
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;
    if (!mounted) return false;
    // Dialogs and other routes on top own the keyboard.
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;
    final mapping =
        ref.read(controllerMappingProvider).value ?? ControllerMapping.defaults;
    final action = mapping.actionFor(event.logicalKey.keyId);
    if (action == null) return false;
    // Swallow repeats of a mapped key too, so a held button does nothing.
    if (event is KeyDownEvent && _filter.accept(action)) {
      if (action != ControllerAction.undoLastSet) _undoArmedSetId = null;
      _run(action);
    }
    return true;
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _haptic() {
    // Feedback is a nicety; a platform without it must not break the press.
    try {
      unawaited(HapticFeedback.mediumImpact().catchError((_) {}));
    } catch (_) {}
  }

  bool _restShown(RestState rest) => rest.isResting(_now());

  Future<void> _run(ControllerAction action) async {
    _haptic();
    try {
      switch (action) {
        case ControllerAction.completeSet:
          final message = await widget.onCompleteSet();
          if (message != null) _say(message);
        case ControllerAction.addRest30:
          if (!_restShown(ref.read(restControllerProvider))) {
            _say('No rest running');
            return;
          }
          await ref.read(restControllerProvider.notifier).addSeconds(30);
          _say('Rest +30 s');
        case ControllerAction.skipRest:
          if (!_restShown(ref.read(restControllerProvider))) {
            _say('No rest running');
            return;
          }
          await ref.read(restControllerProvider.notifier).cancel();
          _say('Rest skipped');
        case ControllerAction.togglePauseRest:
          final setTimer = ref.read(setTimerProvider);
          if (setTimer.isActive) {
            final timer = ref.read(setTimerProvider.notifier);
            await (setTimer.isPaused ? timer.resume() : timer.pause());
            _say(setTimer.isPaused ? 'Timer resumed' : 'Timer paused');
            return;
          }
          final rest = ref.read(restControllerProvider);
          if (!_restShown(rest)) {
            _say('No rest running');
            return;
          }
          final controller = ref.read(restControllerProvider.notifier);
          if (rest.isPaused) {
            await controller.resume();
            _say('Rest resumed');
          } else {
            await controller.pause();
            _say('Rest paused');
          }
        case ControllerAction.undoLastSet:
          await _undo();
      }
    } catch (e) {
      _say('Controller action failed: $e');
    }
  }

  Future<void> _undo() async {
    final last = ref.read(workoutSessionProvider).lastLoggedSet;
    if (last == null) {
      _undoArmedAt = null;
      _undoArmedSetId = null;
      _say('Nothing to undo');
      return;
    }
    final set = last.$2;
    final label = set.isWarmup
        ? 'warm-up set'
        : 'set ${last.$1.workingSetsDone}';
    final armed = _undoArmedAt;
    if (armed == null ||
        _undoArmedSetId != set.id ||
        _now().difference(armed) > _undoWindow) {
      _undoArmedAt = _now();
      _undoArmedSetId = set.id;
      _say('Press again to undo $label');
      return;
    }
    _undoArmedAt = null;
    _undoArmedSetId = null;
    final undone = await ref
        .read(workoutSessionProvider.notifier)
        .undoLastSet();
    if (!undone) return;
    // The rest that followed that set no longer applies.
    await ref.read(restControllerProvider.notifier).cancel();
    _say('Undone: $label');
  }

  @override
  Widget build(BuildContext context) {
    // Keeps the mapping stream alive so presses see the saved buttons.
    ref.watch(controllerMappingProvider);
    return widget.child;
  }
}
