import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/achievements.dart' show achievementCatalogue;
import 'achievements_screen.dart';
import 'fitness_profile_screen.dart';
import 'measurements_screen.dart';
import 'muscle_balance_screen.dart';
import 'muscle_volume_screen.dart';
import 'overview_screen.dart';
import 'photos_screen.dart';
import 'progress_body.dart';
import 'progress_prefs.dart';
import '../common/insets.dart';

void _open(BuildContext context, Widget screen) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

class ProgressTab extends ConsumerWidget {
  const ProgressTab({super.key});

  Future<void> _showAddSheet(BuildContext context) =>
      showModalBottomSheet<void>(
        context: context,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.straighten),
                title: const Text('Log measurements'),
                onTap: () {
                  Navigator.pop(ctx);
                  _open(context, const LogMeasurementsScreen());
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Take progress photo'),
                onTap: () {
                  Navigator.pop(ctx);
                  pickProgressPhoto(context);
                },
              ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ProgressSubTab.fromName(
      ref.watch(progressPrefsProvider).value?.tab,
    );
    final isBody = tab == ProgressSubTab.body;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Progress'),
        actions: [
          if (isBody)
            IconButton(
              tooltip: 'Manage types',
              icon: const Icon(Icons.tune),
              onPressed: () => _open(context, const ManageTypesScreen()),
            ),
        ],
      ),
      floatingActionButton: isBody
          ? FloatingActionButton(
              key: const Key('progress-add'),
              tooltip: 'Add',
              onPressed: () => _showAddSheet(context),
              child: const Icon(Icons.add),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<ProgressSubTab>(
                segments: [
                  for (final t in ProgressSubTab.values)
                    ButtonSegment(value: t, label: Text(t.label)),
                ],
                selected: {tab},
                onSelectionChanged: (s) =>
                    ref.read(settingsRepoProvider).setProgressTab(s.first.name),
              ),
            ),
          ),
          Expanded(
            child: isBody ? const ProgressBodyView() : const _TrainingView(),
          ),
        ],
      ),
    );
  }
}

class _TrainingView extends ConsumerWidget {
  const _TrainingView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final earned = ref.watch(earnedAchievementCountProvider).value;
    Widget card(
      IconData icon,
      String title, {
      Widget? screen,
      String? subtitle,
    }) => Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle),
        trailing: screen == null ? null : const Icon(Icons.chevron_right),
        onTap: screen == null ? null : () => _open(context, screen),
      ),
    );
    return ListView(
      padding: withBottomInset(
        context,
        const EdgeInsets.fromLTRB(16, 0, 16, 16),
      ),
      children: [
        card(Icons.bar_chart, 'Overview', screen: const OverviewScreen()),
        card(
          Icons.accessibility_new,
          'Muscle volume',
          screen: const MuscleVolumeScreen(),
        ),
        card(
          Icons.radar,
          'Fitness profile',
          screen: const FitnessProfileScreen(),
        ),
        card(
          Icons.balance,
          'Muscle balance',
          screen: const MuscleBalanceScreen(),
        ),
        card(
          Icons.emoji_events_outlined,
          'Achievements',
          screen: const AchievementsScreen(),
          subtitle: earned == null
              ? null
              : '$earned / ${achievementCatalogue.length} earned',
        ),
      ],
    );
  }
}
