import 'package:material_ui/material_ui.dart';

import 'measurements_screen.dart';
import 'muscle_balance_screen.dart';

class ProgressTab extends StatelessWidget {
  const ProgressTab({super.key});

  void _open(BuildContext context, Widget screen) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Progress')),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.straighten),
            title: const Text('Measurements'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open(context, const MeasurementsScreen()),
          ),
          // TODO(Task 13): progress photos.
          const ListTile(
            leading: Icon(Icons.photo_camera_outlined),
            title: Text('Photos'),
            subtitle: Text('Coming soon'),
            enabled: false,
          ),
          ListTile(
            leading: const Icon(Icons.balance),
            title: const Text('Muscle balance'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open(context, const MuscleBalanceScreen()),
          ),
        ],
      ),
    );
  }
}
