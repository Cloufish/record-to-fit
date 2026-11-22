import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db.dart';
import '../../data/plan_repo.dart';
import '../../data/providers.dart';
import '../../domain/streak.dart';
import 'milestone_dialog.dart';
import '../../domain/prefill.dart';
import '../../domain/units.dart';
import '../../domain/workout_session.dart';
import '../../platform/workout_service.dart';
import '../routines/exercise_picker.dart';
import 'rest_controller.dart';
import 'set_entry.dart';
import 'start_workout.dart';
import 'workout_providers.dart';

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
        ? '${s.seconds} s'
        : '';
    if (s.weightKg == null) {
      parts.add(amount);
    } else {
      final w = formatWeight(s.weightKg!, unit);
      parts.add('${i == 0 ? w : w.split(' ').first} × $amount');
    }
  }
  return 'Last time: ${parts.join(', ')}';
}

enum _Menu { skip, addSet, addExercise, goTo, discard }

class ActiveWorkoutScreen extends ConsumerStatefulWidget {
  const ActiveWorkoutScreen({super.key});

  @override
  ConsumerState<ActiveWorkoutScreen> createState() => _State();
}

class _State extends ConsumerState<ActiveWorkoutScreen> {
  Timer? _ticker;
  bool _busy = false;
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _complete(SetValues v, {bool warmup = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final session = ref.read(workoutSessionProvider.notifier);
      final Duration rest;
      try {
        rest = await session.completeSet(v, warmup: warmup);
      } catch (e) {
        _say("Couldn't save the set: $e");
        return;
      }
      // The set is saved; a failing alarm or service must not read as a
      // failed save (the in-app timer keeps running regardless).
      try {
        final name =
            ref.read(workoutSessionProvider).current?.exercise.name ?? '';
        await ref
            .read(restControllerProvider.notifier)
            .start(rest, exerciseName: name);
        await ref.read(workoutServiceProvider).update(name);
      } catch (e) {
        _say("Rest alarm couldn't be set: $e");
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _finish() async {
    if (_finishing) return;
    setState(() => _finishing = true);
    try {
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
      if (mounted) Navigator.of(context).pop();
      return;
    }
    await ref.read(restControllerProvider.notifier).cancel();
    final workoutId = ref.read(workoutSessionProvider).workoutId;
    final plan = ref.read(planRepoProvider);
    final workouts = ref.read(workoutRepoProvider);
    final now = ref.read(workoutClockProvider)();
    await ref.read(workoutSessionProvider.notifier).finish();
    await ref.read(workoutServiceProvider).stop();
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
    if (!mounted) return;
    if (milestone != null) await showMilestoneDialog(context, milestone);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _discard() async {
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
      builder: (ctx) => ListView(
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

    final workoutId = session.workoutId;
    if (workoutId == null) {
      // Finished or discarded; the route is being popped.
      return const Scaffold(body: SizedBox.shrink());
    }
    final cur = session.current;
    return Scaffold(
      appBar: AppBar(
        title: Text(cur?.exercise.name ?? 'Workout'),
        actions: [
          TextButton(
            key: const Key('finish-workout'),
            onPressed: _finishing ? null : _finish,
            child: const Text('Finish'),
          ),
          PopupMenuButton<_Menu>(
            key: const Key('workout-menu'),
            onSelected: _onMenu,
            itemBuilder: (_) => const [
              PopupMenuItem(value: _Menu.skip, child: Text('Skip exercise')),
              PopupMenuItem(value: _Menu.addSet, child: Text('Add set')),
              PopupMenuItem(
                value: _Menu.addExercise,
                child: Text('Add exercise'),
              ),
              PopupMenuItem(value: _Menu.goTo, child: Text('Go to exercise')),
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
    final setIndex = session.currentSetIndex;
    final allDone = session.exercises.every((e) => e.isFinished);
    final remaining = ref.read(restControllerProvider.notifier).remaining;
    final showRest =
        rest.isActive && (rest.isPaused || remaining > Duration.zero);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          cur.isFinished
              ? '${cur.exercise.name} — all ${cur.plannedSets} sets done'
              : '${cur.exercise.name} — set ${setIndex + 1} of ${cur.plannedSets}',
          key: const Key('set-header'),
          style: theme.textTheme.titleLarge,
        ),
        last.when(
          loading: () => const SizedBox.shrink(),
          error: (_, _) => const SizedBox.shrink(),
          data: (sets) {
            final text = lastTimeText(sets, unit);
            return text.isEmpty
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(text, key: const Key('last-time')),
                  );
          },
        ),
        if (showRest) _restPanel(theme, remaining, rest),
        const SizedBox(height: 16),
        // Fields are seeded only once the unit and last-session data have
        // both resolved, so prefill never flashes defaults.
        last.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => const SizedBox.shrink(),
          data: (sets) => SetEntry(
            key: ValueKey('${cur.order}-${cur.done.length}-${unit.name}'),
            type: cur.exercise.setType,
            unit: unit,
            busy: _busy,
            initial: prefillFor(
              setIndex: setIndex,
              lastSession: sets,
              target: cur.target,
            ),
            onDone: _complete,
          ),
        ),
        if (allDone) ...[
          const SizedBox(height: 24),
          OutlinedButton(
            onPressed: _finishing ? null : _finish,
            child: const Text('All sets done — finish workout'),
          ),
        ],
      ],
    );
  }

  Widget _restPanel(ThemeData theme, Duration remaining, RestState rest) {
    final controller = ref.read(restControllerProvider.notifier);
    return Card(
      key: const Key('rest-panel'),
      margin: const EdgeInsets.only(top: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              formatCountdown(remaining),
              key: const Key('rest-countdown'),
              style: theme.textTheme.displayMedium,
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton.filledTonal(
                  key: const Key('rest-pause'),
                  tooltip: rest.isPaused ? 'Resume rest' : 'Pause rest',
                  icon: Icon(rest.isPaused ? Icons.play_arrow : Icons.pause),
                  onPressed: rest.isPaused
                      ? controller.resume
                      : controller.pause,
                ),
                const SizedBox(width: 12),
                OutlinedButton(
                  key: const Key('rest-plus30'),
                  onPressed: () => controller.addSeconds(30),
                  child: const Text('+30s'),
                ),
                const SizedBox(width: 12),
                TextButton(
                  key: const Key('rest-skip'),
                  onPressed: controller.cancel,
                  child: const Text('Skip'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
