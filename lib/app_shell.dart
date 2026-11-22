import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'data/providers.dart';
import 'ui/common/labels.dart';
import 'ui/library/library_screen.dart';
import 'ui/progress/muscle_balance_screen.dart';
import 'ui/routines/routines_screen.dart';
import 'ui/workout/start_workout.dart';
import 'ui/workout/workout_tab.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    // This State lives for the whole launch, so the offer is made once.
    WidgetsBinding.instance.addPostFrameCallback((_) => _offerResume());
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
              const _ProgressTab()
            else
              _PlaceholderTab(title: label),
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

class _PlaceholderTab extends StatelessWidget {
  const _PlaceholderTab({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(child: Text('$title coming soon')),
    );
  }
}

class _ProgressTab extends StatelessWidget {
  const _ProgressTab();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Progress')),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.balance),
            title: const Text('Muscle balance'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const MuscleBalanceScreen(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
