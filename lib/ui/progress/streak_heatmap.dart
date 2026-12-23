import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/heatmap.dart';

/// One green per level 1-4 (more sets = stronger), stepped per theme so the
/// faintest still clears 2:1 against the surface.
const _lightGreens = [
  Color(0xFF69BD5E),
  Color(0xFF40A34F),
  Color(0xFF2A7D3A),
  Color(0xFF165C27),
];
const _darkGreens = [
  Color(0xFF1E5A2C),
  Color(0xFF2C8A43),
  Color(0xFF3CBF59),
  Color(0xFF7BE38A),
];

const _cell = 12.0;
const _gap = 3.0;
const _step = _cell + _gap;

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String _tooltip(HeatmapCell c) {
  final d = c.date;
  final what = c.sets == 0
      ? 'no training'
      : '${c.sets} ${c.sets == 1 ? 'set' : 'sets'}';
  return '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}: $what';
}

String _average(double v) =>
    v == 0 ? '0' : (v >= 10 ? v.round().toString() : v.toStringAsFixed(1));

/// A year of training days, shaded by working sets, with the stats line.
class StreakHeatmap extends ConsumerWidget {
  const StreakHeatmap({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final heat = ref.watch(heatmapProvider).value;
    final streak = ref.watch(streakProvider).value;
    if (heat == null) return const SizedBox(height: 160);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final greens = dark ? _darkGreens : _lightGreens;
    final empty = theme.colorScheme.surfaceContainerHighest;
    final label = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    // A month label over the first week whose Monday is in a new month.
    final monthLabels = <Widget>[];
    int? lastMonth;
    for (var w = 0; w < heat.weeks.length; w++) {
      final monday = heat.weeks[w].first!.date;
      if (monday.month != lastMonth) {
        lastMonth = monday.month;
        // Skip a label squeezed against the left edge.
        if (w == 0 &&
            heat.weeks.length > 2 &&
            heat.weeks[2].first!.date.month != monday.month) {
          continue;
        }
        monthLabels.add(
          Positioned(
            left: w * _step,
            child: Text(
              monday.month == 1
                  ? 'Jan ${monday.year}'
                  : _months[monday.month - 1],
              style: label,
            ),
          ),
        );
      }
    }

    final grid = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: heat.weeks.length * _step,
          height: 16,
          child: Stack(clipBehavior: Clip.none, children: monthLabels),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final week in heat.weeks)
              Padding(
                padding: const EdgeInsets.only(right: _gap),
                child: Column(
                  children: [
                    for (final c in week)
                      Padding(
                        padding: const EdgeInsets.only(bottom: _gap),
                        child: c == null
                            ? const SizedBox(width: _cell, height: _cell)
                            : Tooltip(
                                message: _tooltip(c),
                                triggerMode: TooltipTriggerMode.tap,
                                child: Container(
                                  key: ValueKey('heat-${c.date}'),
                                  width: _cell,
                                  height: _cell,
                                  decoration: BoxDecoration(
                                    color: c.level == 0
                                        ? empty
                                        : greens[c.level - 1],
                                    borderRadius: BorderRadius.circular(2),
                                    border: c.date == heat.today
                                        ? Border.all(
                                            color: theme.colorScheme.onSurface,
                                            width: 1.5,
                                          )
                                        : null,
                                  ),
                                ),
                              ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );

    final valueStyle = theme.textTheme.bodyMedium?.copyWith(
      fontWeight: FontWeight.w600,
    );
    Widget stat(String name, String value) => Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '$name: '),
          TextSpan(text: value, style: valueStyle),
        ],
      ),
      style: theme.textTheme.bodyMedium,
    );
    String workouts(int n) => '$n ${n == 1 ? 'workout' : 'workouts'}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Consistency', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          reverse: true, // opens on today
          child: grid,
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text('Less ', style: label),
            for (final c in [empty, ...greens])
              Container(
                width: 10,
                height: 10,
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                decoration: BoxDecoration(
                  color: c,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            Text(' More sets', style: label),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            stat('Average', '${_average(heat.averageSets)} sets/day'),
            stat('Days trained', '${(heat.trainedShare * 100).round()}%'),
            stat('Longest streak', workouts(streak?.longest ?? 0)),
            stat('Current streak', workouts(streak?.streak ?? 0)),
          ],
        ),
      ],
    );
  }
}
