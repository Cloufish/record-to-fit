import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'data/auto_backup.dart';
import 'data/auto_move_service.dart';
import 'domain/auto_move.dart';
import 'data/providers.dart';
import 'platform/notifications.dart';
import 'platform/reminder_scheduler.dart';
import 'ui/common/labels.dart';
import 'ui/library/library_screen.dart';
import 'ui/progress/progress_tab.dart';
import 'ui/routines/routines_screen.dart';
import 'ui/settings/settings_screen.dart';
import 'ui/workout/start_workout.dart';
import 'ui/workout/workout_notice_sync.dart';
import 'ui/workout/workout_tab.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  static const _workoutTab = 0;

  int _index = _workoutTab;
  late final AppLifecycleListener _lifecycle;
  StreamSubscription<String>? _taps;

  @override
  void initState() {
    super.initState();
    // This State lives for the whole launch, so the offer is made once.
    WidgetsBinding.instance.addPostFrameCallback((_) => _offerResume());
    WidgetsBinding.instance.addPostFrameCallback((_) => _reportBackupFailure());
    // Stores earned dates of older history so the Progress card can count them.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(achievementServiceProvider)
          .backfillIfNeeded()
          .catchError((Object _) {});
    });
    // Seeds the learned duration estimate from finished workouts, once.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(estimateServiceProvider)
          .backfillIfNeeded()
          .catchError((Object _) {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _runAutoMove());
    // A weekly automatic backup runs shortly after launch and on every return
    // to the app, if one is due.
    requestAutoBackupFromUi(ref);
    // Reminders are rebuilt on launch and on every return to the app, which
    // also picks up a changed device timezone.
    requestReminderRebuildFromUi(ref);
    _lifecycle = AppLifecycleListener(
      onResume: () {
        requestReminderRebuildFromUi(ref);
        requestAutoBackupFromUi(ref);
        _runAutoMove();
      },
    );
    _taps = notificationTaps.listen(_onNotificationPayload);
    launchNotificationPayload().then(_onNotificationPayload, onError: (_) {});
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _taps?.cancel();
    super.dispose();
  }

  /// A tapped reminder (while running, or the one that launched the app).
  void _onNotificationPayload(String? payload) {
    if (payload == openWorkoutPayload && mounted) {
      setState(() => _index = _workoutTab);
    }
  }

  /// Moves recently missed workouts to the next free day and says so.
  Future<void> _runAutoMove() async {
    try {
      final moves = await ref.read(autoMoveServiceProvider).runIfDue();
      if (moves.isEmpty || !mounted) return;
      final names = {
        for (final r in await ref.read(routineRepoProvider).watchAll().first)
          r.routine.id: r.routine.name,
      };
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(autoMoveNotice(moves, (id) => names[id] ?? 'Workout')),
        ),
      );
    } catch (_) {}
  }

  /// A failed automatic backup is never silent: say so once per launch.
  Future<void> _reportBackupFailure() async {
    try {
      final s = await ref.read(settingsRepoProvider).autoBackup();
      if (!mounted || !s.enabled || s.lastError == null) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Automatic backup needs attention. Open Settings to fix it.',
          ),
        ),
      );
    } catch (_) {}
  }

  Future<void> _offerResume() async {
    final w = await ref.read(workoutRepoProvider).unfinished();
    if (w == null || !mounted) return;
    final resume = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text('Resume workout from ${formatDateTime(w.startedAt)}?'),
        content: Text(w.routineName ?? 'Workout'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Discard'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Resume'),
          ),
        ],
      ),
    );
    if (!mounted || resume == null) return;
    if (resume) {
      await resumeWorkout(context, ref, w.id);
    } else {
      await discardUnfinished(ref, w.id);
    }
  }

  static const _tabs = <(String, IconData)>[
    ('Workout', Icons.fitness_center),
    ('Routines', Icons.list_alt),
    ('Library', Icons.menu_book),
    ('Progress', Icons.show_chart),
    ('Settings', Icons.settings),
  ];

  @override
  Widget build(BuildContext context) {
    // Keeps the workout notification in step with the workout app-wide.
    ref.watch(workoutNoticeSyncProvider);
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          for (final (label, _) in _tabs)
            if (label == 'Workout')
              const WorkoutTab()
            else if (label == 'Routines')
              const RoutinesScreen()
            else if (label == 'Library')
              const LibraryScreen()
            else if (label == 'Progress')
              const ProgressTab()
            else
              const SettingsScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          for (final (label, icon) in _tabs)
            NavigationDestination(icon: Icon(icon), label: label),
        ],
      ),
    );
  }
}
