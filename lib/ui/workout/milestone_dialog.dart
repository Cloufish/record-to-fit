import 'package:material_ui/material_ui.dart';

import '../../domain/streak.dart';

Future<void> showMilestoneDialog(BuildContext context, int streak) =>
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('milestone-dialog'),
        title: Text('🔥 $streak planned workouts in a row!'),
        content: Text(
          'Next milestone: ${nextMilestone(streak)}. Keep it going.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Nice'),
          ),
        ],
      ),
    );
