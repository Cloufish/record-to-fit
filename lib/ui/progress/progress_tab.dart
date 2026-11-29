import 'package:material_ui/material_ui.dart';

import 'fitness_profile_screen.dart';
import 'measurements_screen.dart';
import 'muscle_balance_screen.dart';
import 'muscle_volume_screen.dart';
import 'overview_screen.dart';
import 'photos_screen.dart';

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
            leading: const Icon(Icons.bar_chart),
            title: const Text('Overview'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open(context, const OverviewScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.accessibility_new),
            title: const Text('Muscle volume'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open(context, const MuscleVolumeScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.radar),
            title: const Text('Fitness profile'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open(context, const FitnessProfileScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.straighten),
            title: const Text('Measurements'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open(context, const MeasurementsScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Photos'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open(context, const PhotosScreen()),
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
