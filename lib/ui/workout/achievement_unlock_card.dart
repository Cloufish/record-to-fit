import 'package:material_ui/material_ui.dart';

import '../../domain/achievements.dart';
import '../progress/achievements_screen.dart' show tierColor, tierName;

/// One celebration card listing every achievement a workout unlocked.
/// Shows nothing for an empty list.
Future<void> showAchievementUnlockCard(
  BuildContext context,
  List<AchievementDef> unlocked,
) async {
  if (unlocked.isEmpty) return;
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      key: const Key('achievement-unlock-card'),
      title: Text(
        unlocked.length == 1
            ? '🏆 Achievement unlocked'
            : '🏆 ${unlocked.length} achievements unlocked',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final a in unlocked)
              ListTile(
                key: Key('unlock-${a.id}'),
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.emoji_events,
                  color: tierColor(ctx, a.tier),
                  size: 32,
                ),
                title: Text(a.title),
                subtitle: Text(
                  a.tier == null
                      ? a.description
                      : '${tierName(a.tier)} · ${a.description}',
                ),
              ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Nice'),
        ),
      ],
    ),
  );
}
