import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/fitness_levels.dart';
import '../settings/body_profile_screen.dart';
import 'fitness_providers.dart';
import 'measurement_providers.dart';
import '../common/insets.dart';

const _shortNames = {
  FitnessComponent.strength: 'Strength',
  FitnessComponent.endurance: 'Endurance',
  FitnessComponent.cardio: 'Cardio',
  FitnessComponent.flexibility: 'Flexibility',
  FitnessComponent.bodyFat: 'Body fat',
};

const _whatCounts = {
  FitnessComponent.strength:
      'Your best estimated one-rep max per weighted exercise (sets of 8 reps '
      'or fewer keep it fresh), averaged over the exercises you did in both '
      'periods.',
  FitnessComponent.endurance:
      'Most reps in one set (12 or more at the same or a heavier weight, '
      'bodyweight reps of any count) and your longest holds such as planks, '
      'averaged over the exercises you did in both periods.',
  FitnessComponent.cardio:
      'Minutes of cardio exercises per week over the last 4 weeks.',
  FitnessComponent.flexibility:
      'Minutes of stretching and cool-down exercises per week over the last '
      '4 weeks (a set without a timer counts as 30 s).',
  FitnessComponent.bodyFat:
      'Your body fat %: the value you enter, else an estimate from waist and '
      'neck (and hip) measurements, else your waist size. Lower is better.',
};

/// Radar of the five fitness components against your own past.
class FitnessProfileScreen extends ConsumerWidget {
  const FitnessProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(fitnessProfileProvider);
    final body = ref.watch(bodyProfileProvider).value;
    final sources = ref.watch(bodyFatSourcesProvider).value;
    // Entered % or a waist series work without a body profile.
    final needsBodyProfile =
        body != null &&
        (body.sex == null || body.heightCm == null) &&
        (sources == null ||
            !sources.any((s) => s.source != BodyFatSource.tape));
    return Scaffold(
      appBar: AppBar(title: const Text('Fitness profile')),
      body: profile.when(
        data: (p) => ListView(
          padding: withBottomInset(context, const EdgeInsets.only(bottom: 24)),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(
                '50 means the same as 3 months ago; higher is better. The '
                'faint outline is where you were a month ago.',
              ),
            ),
            SizedBox(height: 300, child: _Radar(profile: p)),
            for (final c in FitnessComponent.values)
              _AxisTile(
                component: c,
                level: p.now[c]!,
                needsBodyProfile:
                    c == FitnessComponent.bodyFat && needsBodyProfile,
              ),
          ],
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Could not load: $e')),
      ),
    );
  }
}

class _Radar extends StatelessWidget {
  const _Radar({required this.profile});
  final FitnessProfile profile;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const comps = FitnessComponent.values;
    const clear = Colors.transparent;
    RadarDataSet set(
      List<double> v,
      Color fill,
      Color border, {
      double width = 2,
      double radius = 3,
    }) => RadarDataSet(
      dataEntries: [for (final x in v) RadarEntry(value: x)],
      fillColor: fill,
      borderColor: border,
      borderWidth: width,
      entryRadius: radius,
    );
    // Axes without data sit at a neutral 50 so a new user does not see a
    // collapsed polygon; their tile shows "—".
    double now(FitnessComponent c) => (profile.now[c]!.level ?? 50).toDouble();
    // A missing outline axis follows the current polygon, so that segment
    // carries no information; with no outline data at all it is omitted.
    final showOutline = comps.any((c) => profile.monthAgo[c]!.level != null);
    double before(FitnessComponent c) =>
        (profile.monthAgo[c]!.level ?? now(c)).toDouble();
    return Padding(
      padding: const EdgeInsets.all(16),
      child: RadarChart(
        RadarChartData(
          radarShape: RadarShape.polygon,
          isMinValueAtCenter: true,
          tickCount: 4,
          ticksTextStyle: const TextStyle(color: clear, fontSize: 1),
          tickBorderData: BorderSide(color: scheme.outlineVariant),
          gridBorderData: BorderSide(color: scheme.outlineVariant),
          radarBorderData: BorderSide(color: scheme.outlineVariant),
          titleTextStyle: Theme.of(context).textTheme.labelMedium,
          getTitle: (i, angle) =>
              RadarChartTitle(text: _shortNames[comps[i]]!, angle: 0),
          dataSets: [
            // Pin the scale to 0..100.
            set(
              [for (final _ in comps) 100],
              clear,
              clear,
              width: 0,
              radius: 0,
            ),
            set([for (final _ in comps) 0], clear, clear, width: 0, radius: 0),
            if (showOutline)
              set(
                [for (final c in comps) before(c)],
                clear,
                scheme.outline.withValues(alpha: 0.6),
                width: 1.5,
                radius: 0,
              ),
            set(
              [for (final c in comps) now(c)],
              scheme.primary.withValues(alpha: 0.25),
              scheme.primary,
            ),
          ],
        ),
      ),
    );
  }
}

class _AxisTile extends StatelessWidget {
  const _AxisTile({
    required this.component,
    required this.level,
    required this.needsBodyProfile,
  });

  final FitnessComponent component;
  final ComponentLevel level;
  final bool needsBodyProfile;

  String? get _subtitle {
    if (needsBodyProfile) return 'Set up body profile';
    if (level.level == null) return level.reason ?? notEnoughData;
    final source = level.source?.label;
    if (!level.stale) return source;
    if (component != FitnessComponent.bodyFat) {
      return '⏳ ${level.daysSinceActivity} days';
    }
    return source == null ? '⏳ measure again' : '⏳ measure again · $source';
  }

  @override
  Widget build(BuildContext context) {
    final subtitle = _subtitle;
    return ListTile(
      key: Key('axis-${component.name}'),
      title: Text(component.label),
      subtitle: subtitle == null ? null : Text(subtitle),
      trailing: Text(
        level.level?.toString() ?? '—',
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
          color: level.stale ? Theme.of(context).disabledColor : null,
        ),
      ),
      onTap: needsBodyProfile
          ? () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const BodyProfileScreen(),
              ),
            )
          : () => _showDetail(context),
    );
  }

  void _showDetail(BuildContext context) {
    final unit = switch (component) {
      FitnessComponent.cardio || FitnessComponent.flexibility => ' min/week',
      FitnessComponent.bodyFat =>
        level.source == BodyFatSource.waist ? ' cm' : ' %',
      _ => '',
    };
    String fmt(double v) => '${v.toStringAsFixed(1)}$unit';
    final change = level.changePct;
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                component.label,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(_whatCounts[component]!),
              if (level.source != null) Text(level.source!.label),
              const SizedBox(height: 12),
              if (level.nowValue != null && level.baseValue != null) ...[
                Text('Now: ${fmt(level.nowValue!)}'),
                Text('3 months ago: ${fmt(level.baseValue!)}'),
              ] else if (change != null)
                Text(
                  '${change >= 0 ? '+' : ''}${change.toStringAsFixed(0)} % '
                  'vs 3 months ago',
                )
              else
                const Text(notEnoughData),
              if (level.stale && component != FitnessComponent.bodyFat)
                Text(
                  'No training for ${level.daysSinceActivity} days; the '
                  'level fades 5 points a week after 2 weeks.',
                ),
            ],
          ),
        ),
      ),
    );
  }
}
