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
import 'training_overview.dart';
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
    final scheme = Theme.of(context).colorScheme;
    Widget tile(
      IconData icon,
      String title,
      Widget screen, {
      String? subtitle,
    }) => ListTile(
      leading: Icon(icon, color: scheme.primary),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _open(context, screen),
    );
    final tiles = [
      tile(
        Icons.bar_chart,
        'Overview',
        const OverviewScreen(),
        subtitle: 'Streak, volume and sets over time',
      ),
      tile(
        Icons.accessibility_new,
        'Muscle volume',
        const MuscleVolumeScreen(),
      ),
      tile(Icons.radar, 'Fitness profile', const FitnessProfileScreen()),
      tile(Icons.balance, 'Muscle balance', const MuscleBalanceScreen()),
      tile(
        Icons.emoji_events_outlined,
        'Achievements',
        const AchievementsScreen(),
        subtitle: earned == null
            ? null
            : '$earned / ${achievementCatalogue.length} earned',
      ),
    ];
    return ListView(
      padding: withBottomInset(
        context,
        const EdgeInsets.fromLTRB(16, 8, 16, 16),
      ),
      children: [
        const ThisWeekCard(),
        const SizedBox(height: 24),
        const RecentRecords(),
        const SizedBox(height: 24),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              children: [
                for (final (i, t) in tiles.indexed) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      indent: 56,
                      color: scheme.outlineVariant,
                    ),
                  t,
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
