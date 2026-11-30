import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/achievement_service.dart';
import '../../data/providers.dart';
import '../../domain/achievements.dart';
import '../common/insets.dart';
import '../common/labels.dart';
import '../library/exercise_progress_chart.dart' show prGold;

const _bronze = Color(0xFFCD7F32);
const _silver = Color(0xFFA8A9AD);

/// Medal colour of a tier; untiered milestones use the theme's primary.
/// All three read on light, dark and black surfaces.
Color tierColor(BuildContext context, Tier? tier) => switch (tier) {
  Tier.bronze => _bronze,
  Tier.silver => _silver,
  Tier.gold => prGold,
  null => Theme.of(context).colorScheme.primary,
};

String tierName(Tier? tier) => switch (tier) {
  Tier.bronze => 'Bronze',
  Tier.silver => 'Silver',
  Tier.gold => 'Gold',
  null => 'Milestone',
};

class AchievementsScreen extends ConsumerWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(achievementsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Achievements')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Could not load: $e')),
        data: (list) => CustomScrollView(
          slivers: [
            for (final g in AchievementGroup.values)
              ..._group(context, g, [
                for (final a in list)
                  if (a.def.group == g) a,
              ]),
            SliverPadding(padding: withBottomInset(context, EdgeInsets.zero)),
          ],
        ),
      ),
    );
  }

  List<Widget> _group(
    BuildContext context,
    AchievementGroup group,
    List<AchievementState> items,
  ) {
    if (items.isEmpty) return const [];
    final earned = items.where((a) => a.earned).length;
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        sliver: SliverToBoxAdapter(
          child: Text(
            '${group.label} · $earned / ${items.length}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverGrid.builder(
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 240,
            mainAxisExtent:
                168 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 3.0),
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          itemCount: items.length,
          itemBuilder: (_, i) => AchievementTile(state: items[i]),
        ),
      ),
    ];
  }
}

class AchievementTile extends StatelessWidget {
  const AchievementTile({super.key, required this.state});
  final AchievementState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final def = state.def;
    final earned = state.earned;
    final color = earned
        ? tierColor(context, def.tier)
        : theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5);
    final Widget footer;
    if (earned) {
      footer = Text(
        formatDate(state.earnedOn!),
        key: Key('ach-date-${def.id}'),
        style: theme.textTheme.labelMedium?.copyWith(color: color),
      );
    } else if (state.hidden) {
      footer = Text(
        'Log your body weight to unlock',
        key: Key('ach-hint-${def.id}'),
        style: theme.textTheme.labelMedium,
      );
    } else {
      footer = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LinearProgressIndicator(value: state.progress.clamp(0.0, 1.0)),
          const SizedBox(height: 4),
          Text(
            state.label,
            key: Key('ach-progress-${def.id}'),
            style: theme.textTheme.labelMedium,
          ),
        ],
      );
    }
    return Semantics(
      excludeSemantics: true,
      label:
          '${def.title}, ${earned ? 'earned' : 'locked'}'
          '${def.tier == null ? '' : ', ${tierName(def.tier)}'}',
      child: Card(
        key: Key('ach-${def.id}'),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                earned ? Icons.emoji_events : Icons.emoji_events_outlined,
                color: color,
                size: 32,
              ),
              const SizedBox(height: 6),
              Text(
                def.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 2),
              Expanded(
                child: Text(
                  def.description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ),
              footer,
            ],
          ),
        ),
      ),
    );
  }
}
