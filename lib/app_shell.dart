import 'package:material_ui/material_ui.dart';

import 'ui/library/library_screen.dart';
import 'ui/progress/muscle_balance_screen.dart';
import 'ui/routines/routines_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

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
            if (label == 'Routines')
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
