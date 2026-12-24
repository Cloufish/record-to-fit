import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db.dart';
import '../../data/plan_repo.dart';
import '../../data/providers.dart';
import '../../domain/achievements.dart';
import '../../domain/streak.dart';
import 'achievement_unlock_card.dart';
import 'controller_input.dart';
import 'exercise_queue.dart';
import 'how_to_card.dart';
import 'logged_sets.dart';
import 'milestone_dialog.dart';
import '../../domain/duration_format.dart';
import '../../domain/prefill.dart';
import '../../domain/units.dart';
import '../../domain/workout_session.dart';
import '../../platform/rest_alarm.dart';
import '../../platform/screen_awake.dart';
import '../../platform/workout_lock.dart';
import '../routines/exercise_picker.dart';
import '../settings/workout_lock_section.dart';
import 'rest_controller.dart';
import 'set_entry.dart';
import 'start_workout.dart';
import 'workout_providers.dart';
import 'workout_summary_screen.dart';
import '../common/hold_to_confirm_button.dart';
import '../common/exercise_note.dart';
import '../common/insets.dart';
import '../common/reps_seconds_toggle.dart';
import '../type.dart';

/// The optional celebrations after a finished workout: the streak milestone
/// first, then the achievements card.
@visibleForTesting
Future<void> showFinishCelebrations(
  BuildContext context, {
  int? milestone,
  List<AchievementDef> unlocked = const [],
}) async {
  if (milestone != null) await showMilestoneDialog(context, milestone);
  if (context.mounted) await showAchievementUnlockCard(context, unlocked);
}

/// Elapsed workout time: mm:ss, or h:mm:ss from one hour.
String formatElapsed(Duration d) {
  final s = d.isNegative ? 0 : d.inSeconds;
  final h = s ~/ 3600;
  final mm = ((s % 3600) ~/ 60).toString().padLeft(2, '0');
  final ss = (s % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
}

String formatCountdown(Duration d) {
  final s = d.inSeconds;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// "Last time: 80 kg × 8, 80 × 8, 80 × 7" - the unit is shown once.
String lastTimeText(List<WorkoutSet> sets, WeightUnit unit) {
  final working = sets.where((s) => !s.isWarmup).toList();
  if (working.isEmpty) return '';
  final parts = <String>[];
  for (var i = 0; i < working.length; i++) {
    final s = working[i];
    final amount = s.reps != null
        ? '${s.reps}'
        : s.seconds != null
        ? formatDuration(s.seconds!)
        : '';
    final rpe = s.rpe == null ? '' : ' @ ${formatRpe(s.rpe!)}';
    if (s.weightKg == null) {
      parts.add('$amount$rpe');
    } else {
      final w = formatWeight(s.weightKg!, unit);
      parts.add('${i == 0 ? w : w.split(' ').first} × $amount$rpe');
    }
  }
  return 'Last time: ${parts.join(', ')}';
}

enum _Menu { skip, addSet, addExercise, goTo, discard }

enum _Completed { saved, savedAlarmFailed, failed }

class ActiveWorkoutScreen extends ConsumerStatefulWidget {
  const ActiveWorkoutScreen({super.key});

  @override
  ConsumerState<ActiveWorkoutScreen> createState() => _State();
}

class _State extends ConsumerState<ActiveWorkoutScreen>
    with WidgetsBindingObserver {
  Timer? _ticker;
  bool _busy = false;
  bool _finishing = false;
  late final ScreenAwake _awake;
  late final WorkoutLock _lock;
  int _ticks = 0;

  /// Reaches the current [SetEntry] so the controller can submit its fields.
  /// Renewed whenever the entry is rebuilt for a new set.
  GlobalKey<SetEntryState>? _entryKey;
  String? _entryId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _awake = ref.read(screenAwakeProvider);
    _lock = ref.read(workoutLockProvider.notifier);
    // The screen staying on is a convenience; never let it break the workout.
    unawaited(_awake.enable().catchError((_) {}));
    final startedId = ref.read(workoutSessionProvider).workoutId;
    if (startedId != null) unawaited(_autoLock(startedId));
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      _tick();
    });
  }

  /// Ends a rest whose time has passed and refreshes the clocks.
  void _tick() {
    if (!mounted) return;
    unawaited(ref.read(restControllerProvider.notifier).expireIfDue());
    // Clear a stale lock state if the system unpinned behind our back.
    if (++_ticks % 5 == 0) unawaited(_lock.refresh());
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _tick();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _lock.cancelPolling();
    unawaited(_awake.disable().catchError((_) {}));
    super.dispose();
  }

  /// Complete set from the controller: logs exactly what Done would submit.
  Future<String?> _completeFromController() async {
    if (_busy || _finishing) return null;
    final session = ref.read(workoutSessionProvider);
    if (_resting()) {
      final left = ref.read(restControllerProvider.notifier).remaining;
      return 'Resting — ${formatCountdown(left)} left';
    }
    final entry = _entryKey?.currentState;
    if (session.current == null || entry == null) {
      return 'Not ready to log a set yet';
    }
    final pending = entry.pending;
    if (pending == null) return 'Check the weight - nothing logged';
    final label = pending.warmup
        ? 'Warm-up'
        : 'Set ${session.currentSetIndex + 1}';
    final result = await _complete(pending.values, warmup: pending.warmup);
    // Errors were already shown by _complete.
    return result == _Completed.saved ? '$label logged' : null;
  }

  bool _resting() => ref
      .read(restControllerProvider)
      .isResting(ref.read(workoutClockProvider)());

  Future<_Completed> _complete(SetValues v, {bool warmup = false}) async {
    if (_busy || _resting()) return _Completed.failed;
    setState(() => _busy = true);
    var result = _Completed.saved;
    try {
      final session = ref.read(workoutSessionProvider.notifier);
      final Duration rest;
      try {
        rest = await session.completeSet(v, warmup: warmup);
      } catch (e) {
        _say("Couldn't save the set: $e");
        return _Completed.failed;
      }
      // The set is saved; a failing alarm or service must not read as a
      // failed save (the in-app timer keeps running regardless).
      try {
        final name =
            ref.read(workoutSessionProvider).current?.exercise.name ?? '';
        // No rest after the last planned set of the workout, or for a 0 s rest.
        final last = ref
            .read(workoutSessionProvider)
            .exercises
            .every((e) => e.isFinished);
        if (rest > Duration.zero && !last) {
          await ref
              .read(restControllerProvider.notifier)
              .start(rest, exerciseName: name);
        } else {
          // No new rest: still remove the previous "Rest over" from the shade.
          await ref.read(restAlarmProvider).clearShown();
        }
      } catch (e) {
        result = _Completed.savedAlarmFailed;
        _say("Rest alarm couldn't be set: $e");
      }
      return result;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Pins the phone at the start of a workout when the setting is on, and
  /// explains the system setting if the pin did not take hold.
  Future<void> _autoLock(int workoutId) async {
    try {
      final enabled = await ref.read(settingsRepoProvider).workoutLockEnabled();
      if (!enabled || !mounted) return;
      final lock = ref.read(workoutLockProvider.notifier);
      final already = ref.read(workoutLockProvider);
      final pinned = await lock.autoLockFor(workoutId);
      if (!pinned && !already && mounted) {
        await showLockSetupSheet(context, ref);
      }
    } catch (_) {
      // The lock is optional; never break the workout.
    }
  }

  /// True when the phone is not pinned or the owner just proved who they are.
  Future<bool> _confirmUnlocked() async {
    final ok = await ref
        .read(workoutLockProvider.notifier)
        .confirm('Unlock to continue');
    if (!ok) _say('Not unlocked');
    return ok;
  }

  Future<void> _releaseLock() =>
      ref.read(workoutLockProvider.notifier).release();

  Future<void> _toggleLock() async {
    final lock = ref.read(workoutLockProvider.notifier);
    // The owner may have unpinned with the system gesture.
    await lock.refresh();
    if (ref.read(workoutLockProvider)) {
      if (!await lock.unlock()) _say('Not unlocked');
    } else {
      final ok = await lock.lock();
      if (!ok && mounted) await showLockSetupSheet(context, ref);
    }
  }

  void _holdHint() {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          key: Key('hold-finish-hint'),
          content: Text('Hold Finish to end the workout'),
          duration: Duration(seconds: 2),
        ),
      );
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _finish() async {
    if (_finishing) return;
    // Guard first: a double tap must not prompt for auth twice.
    setState(() => _finishing = true);
    try {
      if (!await _confirmUnlocked() || !mounted) return;
      await _finishWorkout();
    } finally {
      if (mounted) setState(() => _finishing = false);
    }
  }

  Future<void> _finishWorkout() async {
    if (!ref.read(workoutSessionProvider).hasWorkingSets) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Nothing logged — discard this workout?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Keep logging'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Discard'),
            ),
          ],
        ),
      );
      if (discard != true || !mounted) return;
      final id = ref.read(workoutSessionProvider).workoutId;
      if (id != null) await discardUnfinished(ref, id);
      await _releaseLock();
      if (mounted) Navigator.of(context).pop();
      return;
    }
    await ref.read(restControllerProvider.notifier).cancel();
    final workoutId = ref.read(workoutSessionProvider).workoutId;
    final plan = ref.read(planRepoProvider);
    final workouts = ref.read(workoutRepoProvider);
    final now = ref.read(workoutClockProvider)();
    final lock = ref.read(workoutLockProvider.notifier);
    final service = ref.read(achievementServiceProvider);
    await ref.read(workoutSessionProvider.notifier).finish();
    // Unpin first: the celebrations below are optional and may be slow.
    await lock.release();
    // Celebrate when this workout is what pushed the streak onto a milestone.
    int? milestone;
    try {
      final before = await loadStreak(
        plan,
        workouts,
        now,
        excludeWorkoutId: workoutId,
      );
      final after = await loadStreak(plan, workouts, now);
      if (after.streak > before.streak && isMilestone(after.streak)) {
        milestone = after.streak;
      }
    } catch (_) {
      // The celebration is optional; never block finishing.
    }
    var unlocked = <AchievementDef>[];
    try {
      final ids = await service.checkAfterWorkout().timeout(
        const Duration(seconds: 3),
      );
      unlocked = [for (final id in ids) ?achievementById(id)];
    } catch (_) {
      // Achievements are optional; never block finishing.
    }
    if (!mounted) return;
    await showFinishCelebrations(
      context,
      milestone: milestone,
      unlocked: unlocked,
    );
    if (!mounted) return;
    if (workoutId == null) {
      Navigator.of(context).pop();
      return;
    }
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => WorkoutSummaryScreen(workoutId: workoutId),
      ),
    );
  }

  Future<void> _discard() async {
    if (!await _confirmUnlocked() || !mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard workout?'),
        content: const Text('All sets logged so far will be deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final id = ref.read(workoutSessionProvider).workoutId;
    if (id != null) await discardUnfinished(ref, id);
    await _releaseLock();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _addExercise() async {
    ref.invalidate(pickerFilterProvider);
    final id = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (_) => const ExercisePicker()),
    );
    if (id == null) return;
    final session = ref.read(workoutSessionProvider.notifier);
    await session.addExercise(id);
    session.goToExercise(ref.read(workoutSessionProvider).exercises.length - 1);
  }

  Future<void> _goTo() async {
    final exercises = ref.read(workoutSessionProvider).exercises;
    final order = await showModalBottomSheet<int>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          children: [
            for (final e in exercises)
              ListTile(
                title: Text(e.exercise.name),
                subtitle: Text('${e.workingSetsDone}/${e.plannedSets} sets'),
                trailing: e.isFinished ? const Icon(Icons.check) : null,
                onTap: () => Navigator.of(ctx).pop(e.order),
              ),
          ],
        ),
      ),
    );
    if (order != null) {
      ref.read(workoutSessionProvider.notifier).goToExercise(order);
    }
  }

  void _onMenu(_Menu m) {
    final session = ref.read(workoutSessionProvider.notifier);
    switch (m) {
      case _Menu.skip:
        session.skipExercise();
      case _Menu.addSet:
        session.addSet();
      case _Menu.addExercise:
        _addExercise();
      case _Menu.goTo:
        _goTo();
      case _Menu.discard:
        _discard();
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(workoutSessionProvider);
    final unit = ref.watch(weightUnitProvider);
    final rest = ref.watch(restControllerProvider);
    final locked = ref.watch(workoutLockProvider);

    final workoutId = session.workoutId;
    if (workoutId == null) {
      // Finished or discarded; the route is being popped.
      return const Scaffold(body: SizedBox.shrink());
    }
    final cur = session.current;
    return PopScope(
      canPop: !locked,
      child: ControllerInput(
        onCompleteSet: _completeFromController,
        child: Scaffold(
          appBar: AppBar(
            titleSpacing: 0,
            title: session.startedAt == null
                ? null
                : Tooltip(
                    message: 'Workout time',
                    child: Text(
                      formatElapsed(
                        ref
                            .read(workoutClockProvider)()
                            .difference(session.startedAt!),
                      ),
                      key: const Key('workout-clock'),
                      style: numeralStyle(
                        24,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
            actions: [
              IconButton(
                key: const Key('lock-toggle'),
                tooltip: locked ? 'Unlock' : 'Lock phone to app',
                icon: Icon(locked ? Icons.lock : Icons.lock_open),
                onPressed: _toggleLock,
              ),
              // Hold-to-finish: a tap aimed at Done that lands up here must
              // never end the workout.
              HoldToConfirmButton(
                key: const Key('finish-workout'),
                label: 'Finish',
                onConfirmed: _finishing ? null : _finish,
                onShortTap: _holdHint,
              ),
              PopupMenuButton<_Menu>(
                key: const Key('workout-menu'),
                onSelected: _onMenu,
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: _Menu.skip,
                    child: Text('Skip exercise'),
                  ),
                  PopupMenuItem(value: _Menu.addSet, child: Text('Add set')),
                  PopupMenuItem(
                    value: _Menu.addExercise,
                    child: Text('Add exercise'),
                  ),
                  PopupMenuItem(
                    value: _Menu.goTo,
                    child: Text('Go to exercise'),
                  ),
                  PopupMenuItem(
                    value: _Menu.discard,
                    child: Text('Discard workout'),
                  ),
                ],
              ),
            ],
          ),
          body: unit.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('$e')),
            data: (u) => cur == null
                ? _empty()
                : _body(context, session, cur, u, rest, workoutId),
          ),
        ),
      ),
    );
  }

  Widget _empty() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('No exercises yet.'),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _addExercise,
            child: const Text('Add exercise'),
          ),
        ],
      ),
    ),
  );

  Widget _body(
    BuildContext context,
    WorkoutSessionState session,
    SessionExercise cur,
    WeightUnit unit,
    RestState rest,
    int workoutId,
  ) {
    final theme = Theme.of(context);
    final last = ref.watch(lastSessionProvider((cur.exercise.id, workoutId)));
    final progression = ref.watch(progressionSettingsProvider).value;
    final equipment = cur.exercise.equipment?.toLowerCase();
    final plateConfig = equipment == 'barbell' || equipment == 'e-z curl bar'
        ? ref.watch(plateConfigProvider).value
        : null;
    final setIndex = session.currentSetIndex;
    final allDone = session.exercises.every((e) => e.isFinished);
    final remaining = ref.read(restControllerProvider.notifier).remaining;
    final showRest = rest.isResting(ref.read(workoutClockProvider)());

    final muted = theme.colorScheme.onSurfaceVariant;
    return ListView(
      padding: withBottomInset(
        context,
        const EdgeInsets.fromLTRB(20, 4, 20, 20),
      ),
      children: [
        Text(
          cur.exercise.name,
          key: const Key('exercise-name'),
          style: titleNarrow(32, color: theme.colorScheme.onSurface),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _SetDots(
              done: cur.done.where((s) => !s.isWarmup).length,
              planned: cur.plannedSets,
              current: cur.isFinished ? null : setIndex,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                cur.isFinished
                    ? 'All ${cur.plannedSets} sets done'
                    : 'Set ${setIndex + 1} of ${cur.plannedSets}',
                key: const Key('set-header'),
                style: vary(theme.textTheme.titleMedium, weight: 620),
              ),
            ),
          ],
        ),
        last.when(
          loading: () => const SizedBox.shrink(),
          error: (_, _) => const SizedBox.shrink(),
          data: (sets) {
            final text = lastTimeText(sets, unit);
            return text.isEmpty
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      text,
                      key: const Key('last-time'),
                      style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                    ),
                  );
          },
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: ExerciseNote(exerciseId: cur.exercise.id),
        ),
        if (showRest) _restPanel(theme, remaining, rest),
        const SizedBox(height: 24),
        // Fields are seeded only once the unit and last-session data have
        // both resolved, so prefill never flashes defaults.
        if (progression == null)
          const Center(child: CircularProgressIndicator())
        else
          last.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => const SizedBox.shrink(),
            data: (sets) {
              final suggestion = prefillWithProgression(
                setIndex: setIndex,
                lastSession: sets,
                target: cur.target,
                type: cur.type,
                category: cur.exercise.category,
                settings: progression,
                unit: unit,
              );
              // Once a working set is logged, its weight carries over and
              // the progression step no longer applies.
              final previous = cur.done.where((s) => !s.isWarmup).lastOrNull;
              final base = previous == null
                  ? suggestion.values
                  : prefillFor(
                      setIndex: setIndex,
                      lastSession: sets,
                      target: cur.target,
                      type: cur.type,
                    );
              final values = previous == null
                  ? base
                  : SetValues(
                      weightKg: previous.weightKg,
                      reps: base.reps,
                      seconds: base.seconds,
                    );
              final hint = previous == null ? suggestion.hint : null;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 20),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: RepsSecondsToggle(
                        key: const Key('set-type-toggle'),
                        exerciseType: cur.exercise.setType,
                        value: cur.type,
                        enabled: !_busy,
                        onChanged: ref
                            .read(workoutSessionProvider.notifier)
                            .setCurrentType,
                      ),
                    ),
                  ),
                  SetEntry(
                    // A changed carried weight reaches an untouched weight field
                    // via didUpdateWidget; typed values are never reseeded.
                    key: _entryKeyFor(
                      '${cur.order}-${cur.done.length}-${unit.name}-${cur.type.name}',
                    ),
                    type: cur.type,
                    unit: unit,
                    busy: _busy,
                    locked: showRest,
                    initial: values,
                    plates: plateConfig,
                    ezBar: equipment == 'e-z curl bar',
                    trackRpe: ref.watch(trackRpeProvider).value ?? true,
                    onDone: _complete,
                  ),
                  if (hint != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        hint.text,
                        key: const Key('progression-hint'),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        if (allDone) ...[
          const SizedBox(height: 24),
          FilledButton.tonal(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
            ),
            onPressed: _finishing ? null : _finish,
            child: const Text('All sets done — finish workout'),
          ),
        ],
        const SizedBox(height: 28),
        const ExerciseQueue(),
        LoggedSets(unit: unit),
        const SizedBox(height: 16),
        _howTo(cur, setIndex),
      ],
    );
  }

  /// Open on the first set of an exercise, closed afterwards, unless the
  /// owner toggled it.
  Widget _howTo(SessionExercise cur, int setIndex) {
    final open = ref.watch(howToOpenProvider)[cur.exercise.id] ?? setIndex == 0;
    return HowToCard(
      exercise: cur.exercise,
      expanded: open,
      onToggle: () =>
          ref.read(howToOpenProvider.notifier).set(cur.exercise.id, !open),
    );
  }

  /// A new key per set so the fields reseed, reachable for the controller.
  GlobalKey<SetEntryState> _entryKeyFor(String id) {
    if (_entryId != id || _entryKey == null) {
      _entryId = id;
      _entryKey = GlobalKey<SetEntryState>();
    }
    return _entryKey!;
  }

  /// While resting the countdown is the biggest thing on the screen.
  Widget _restPanel(ThemeData theme, Duration remaining, RestState rest) {
    final controller = ref.read(restControllerProvider.notifier);
    final scheme = theme.colorScheme;
    final big = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size.fromHeight(56)),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
    return Container(
      key: const Key('rest-panel'),
      margin: const EdgeInsets.only(top: 20),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        children: [
          Text(
            rest.isPaused ? 'Rest paused' : 'Rest',
            style: labelQuiet(
              theme.textTheme.titleSmall,
              color: scheme.onSurfaceVariant,
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              formatCountdown(remaining),
              key: const Key('rest-countdown'),
              style: numeralStyle(
                104,
                color: rest.isPaused ? scheme.onSurfaceVariant : scheme.primary,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: FilledButton.tonal(
                  key: const Key('rest-pause'),
                  style: big,
                  onPressed: rest.isPaused
                      ? controller.resume
                      : controller.pause,
                  child: Tooltip(
                    message: rest.isPaused ? 'Resume rest' : 'Pause rest',
                    child: Icon(rest.isPaused ? Icons.play_arrow : Icons.pause),
                  ),
                ),
              ),
              Expanded(
                child: OutlinedButton(
                  key: const Key('rest-plus30'),
                  style: big,
                  onPressed: () => controller.addSeconds(30),
                  child: const Text('+30 s'),
                ),
              ),
              Expanded(
                child: FilledButton(
                  key: const Key('rest-skip'),
                  style: big,
                  onPressed: controller.cancel,
                  child: const Text('Skip'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One dot per planned set: filled when done, ringed in the accent for the
/// current set, hollow for the rest.
class _SetDots extends StatelessWidget {
  const _SetDots({
    required this.done,
    required this.planned,
    required this.current,
  });

  final int done;
  final int planned;
  final int? current;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final count = planned > done ? planned : done;
    if (count > 12) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 5,
      children: [
        for (var i = 0; i < count; i++)
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < done ? scheme.onSurface : null,
              border: i < done
                  ? null
                  : Border.all(
                      color: i == current ? scheme.primary : scheme.outline,
                      width: i == current ? 2.5 : 1.5,
                    ),
            ),
          ),
      ],
    );
  }
}
