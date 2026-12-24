import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/plan_repo.dart' show MonthData;
import '../../data/providers.dart';
import '../../domain/plan.dart';
import '../../domain/routine_colors.dart';
import '../../domain/streak.dart';
import '../routines/color_swatch_row.dart';
import '../routines/routines_screen.dart';
import 'day_sheet.dart';
import '../type.dart';
import 'start_workout.dart';
import 'weekly_plan_screen.dart';

const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
const _weekdayHeads = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String streakLine(int streak) => streak == 0
    ? 'Start your streak today'
    : '🔥 Streak: $streak planned ${streak == 1 ? 'workout' : 'workouts'} in a row';

/// Streak line plus a Monday-first month grid; sits at the top of the
/// Workout tab.
class CalendarSection extends ConsumerStatefulWidget {
  const CalendarSection({super.key});

  @override
  ConsumerState<CalendarSection> createState() => _State();
}

class _State extends ConsumerState<CalendarSection> {
  late final AppLifecycleListener _lifecycle;
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    final now = ref.read(workoutClockProvider)();
    _month = DateTime(now.year, now.month);
    // After midnight the streak, marks and "today" must be recomputed.
    _lifecycle = AppLifecycleListener(
      onResume: () {
        ref.invalidate(streakProvider);
        ref.invalidate(calendarMonthProvider);
        if (mounted) setState(() {});
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _shift(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

  @override
  Widget build(BuildContext context) {
    final today = dayOf(ref.watch(workoutClockProvider)());
    final streak = ref.watch(streakProvider).value;
    final data = ref.watch(calendarMonthProvider(_month)).value;
    final routines = ref.watch(routinesProvider).value ?? const [];
    final names = {for (final r in routines) r.routine.id: r.routine.name};
    final colorIndexes = ref.watch(routineColorsProvider).value ?? const {};
    Color? colorOf(int? id) {
      final i = id == null ? null : colorIndexes[id];
      return i == null ? null : routineColorAt(i);
    }

    // Routines shown in this month, in routine order, for the legend.
    final inMonth = <int>{
      for (final d in data?.days ?? <DayPlan>[])
        if (d.planned && d.routineId != null) d.routineId!,
      for (final id in data?.routineByDay.values ?? <int?>[]) ?id,
    };
    final legend = [
      for (final r in routines)
        if (inMonth.contains(r.routine.id) && colorOf(r.routine.id) != null)
          (r.routine.name, colorOf(r.routine.id)!),
    ];

    final byDate = {for (final d in data?.days ?? <DayPlan>[]) d.date: d};
    final lead = _month.weekday - 1;
    final count = DateTime(_month.year, _month.month + 1, 0).day;
    final cells = <Widget>[
      for (var i = 0; i < lead; i++) const SizedBox.shrink(),
      for (var n = 1; n <= count; n++)
        _cell(
          context,
          DateTime(_month.year, _month.month, n),
          today,
          byDate,
          data,
          names,
          colorOf,
        ),
    ];
    while (cells.length % 7 != 0) {
      cells.add(const SizedBox.shrink());
    }

    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        streakLine(streak?.streak ?? 0),
                        key: const Key('streak-line'),
                        style: vary(
                          Theme.of(context).textTheme.titleMedium,
                          weight: 680,
                        ),
                      ),
                    ),
                  ),
                  TextButton(
                    key: const Key('edit-weekly-plan'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const WeeklyPlanScreen(),
                      ),
                    ),
                    child: const Text('Edit weekly plan'),
                  ),
                ],
              ),
              Row(
                children: [
                  IconButton(
                    key: const Key('prev-month'),
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => _shift(-1),
                  ),
                  Expanded(
                    child: Text(
                      '${_monthNames[_month.month - 1]} ${_month.year}',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    key: const Key('next-month'),
                    icon: const Icon(Icons.chevron_right),
                    onPressed: () => _shift(1),
                  ),
                ],
              ),
              Row(
                children: [
                  for (final h in _weekdayHeads)
                    Expanded(
                      child: Center(
                        child: Text(
                          h,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                    ),
                ],
              ),
              for (var r = 0; r < cells.length; r += 7)
                Row(
                  children: [
                    for (final c in cells.sublist(r, r + 7)) Expanded(child: c),
                  ],
                ),
              if (legend.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Wrap(
                    key: const Key('calendar-legend'),
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      for (final (name, color) in legend)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            RoutineColorDot(color: color),
                            const SizedBox(width: 4),
                            Text(
                              name,
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              if (streak?.atRisk ?? false)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text('Streak at risk: train today to keep it'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openDay(DayPlan plan, String? routineName) async {
    final request = await showDaySheet(
      context,
      ref,
      plan,
      routineName: routineName,
    );
    if (request == null || !mounted) return;
    // This section outlives the sheet, so its ref/context stay valid.
    await startWorkout(context, ref, routineId: request.routineId);
  }

  Widget _cell(
    BuildContext context,
    DateTime date,
    DateTime today,
    Map<DateTime, DayPlan> byDate,
    MonthData? data,
    Map<int, String> names,
    Color? Function(int?) colorOf,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final plan = byDate[date] ?? DayPlan(date: date, planned: false);
    final mark = data?.marks[date];
    final planColor = colorOf(plan.planned ? plan.routineId : null);
    // The day's own first workout wins; a day matched by grace falls back to
    // its planned routine.
    final trainedId = (data?.routineByDay.containsKey(date) ?? false)
        ? data!.routineByDay[date]
        : plan.routineId;
    final trainedColor = colorOf(trainedId) ?? trainedFallbackColor;
    // (glyph, glyph colour, fill, outline) of the circle; null fill and
    // outline mean no circle (free skips and moves stay plain text).
    final (
      String glyph,
      Color glyphColor,
      Color? fill,
      Color? outline,
    ) = switch (mark) {
      DayMark.trained => ('✓', Colors.white, trainedColor, null),
      DayMark.missed || DayMark.skippedMissed => (
        '✗',
        scheme.error,
        null,
        planColor ?? scheme.outline,
      ),
      DayMark.pending => (
        '●',
        planColor ?? scheme.primary,
        null,
        planColor ?? scheme.primary,
      ),
      DayMark.plannedFuture => (
        '',
        scheme.primary,
        null,
        planColor ?? scheme.primary,
      ),
      DayMark.skippedFree => (
        plan.moved ? 'moved' : 'skip',
        scheme.outline,
        null,
        null,
      ),
      _ => ('', scheme.outline, null, null),
    };
    final circled = fill != null || outline != null;
    final isToday = date == today;
    final label = plan.planned ? (names[plan.routineId] ?? 'Workout') : null;
    return InkWell(
      key: Key('day-${date.day}'),
      onTap: () => _openDay(plan, names[plan.routineId]),
      child: Container(
        height: 58,
        margin: const EdgeInsets.all(1),
        decoration: isToday
            ? BoxDecoration(
                border: Border.all(color: scheme.primary),
                borderRadius: BorderRadius.circular(6),
              )
            : null,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('${date.day}', style: Theme.of(context).textTheme.labelMedium),
            circled
                ? Container(
                    key: Key('mark-${date.day}'),
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: fill,
                      shape: BoxShape.circle,
                      border: outline == null
                          ? null
                          : Border.all(color: outline, width: 2),
                    ),
                    child: Text(
                      glyph,
                      style: TextStyle(
                        color: glyphColor,
                        fontSize: 13,
                        height: 1,
                      ),
                    ),
                  )
                : SizedBox(
                    height: 24,
                    child: Center(
                      child: Text(
                        glyph,
                        style: TextStyle(color: glyphColor, fontSize: 10),
                      ),
                    ),
                  ),
            Text(
              label ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 9),
            ),
          ],
        ),
      ),
    );
  }
}
