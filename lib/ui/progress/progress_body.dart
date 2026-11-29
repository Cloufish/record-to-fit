import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db.dart';
import '../../data/photo_repo.dart';
import '../../data/providers.dart';
import '../../domain/units.dart';
import '../common/labels.dart';
import '../workout/workout_providers.dart';
import 'measurement_chart_screen.dart';
import 'measurement_format.dart';
import 'measurement_providers.dart';
import 'measurements_screen.dart';
import 'photos_screen.dart';
import 'progress_prefs.dart';
import '../common/insets.dart';

const _bodyFatMetric = 'bodyfat';

String _typeMetric(int id) => 'type:$id';

/// The Body sub-tab: progress pictures, one measurement chart with metric
/// chips and the history of the selected metric.
class ProgressBodyView extends ConsumerWidget {
  const ProgressBodyView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final types = ref.watch(activeMeasurementTypesProvider).value ?? const [];
    final stored = ref.watch(progressPrefsProvider).value?.metric;
    final selected = _resolveMetric(stored, types);
    return ListView(
      padding: withBottomInset(
        context,
        const EdgeInsets.fromLTRB(16, 8, 16, 96),
      ),
      children: [
        const _PicturesRow(),
        const SizedBox(height: 16),
        _RangeBar(ref.watch(progressRangeProvider)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final t in types)
              _chip(ref, t.name, _typeMetric(t.id), selected),
            _chip(ref, 'Body fat (est.)', _bodyFatMetric, selected),
          ],
        ),
        const SizedBox(height: 8),
        if (selected == _bodyFatMetric)
          const _BodyFatSection()
        else if (selected != null)
          _TypeSection(
            type: types.firstWhere((t) => _typeMetric(t.id) == selected),
          ),
      ],
    );
  }

  /// The stored choice if it still exists, else body weight (or the first).
  static String? _resolveMetric(String? stored, List<MeasurementType> types) {
    if (stored == _bodyFatMetric) return stored;
    if (stored != null && types.any((t) => _typeMetric(t.id) == stored)) {
      return stored;
    }
    if (types.isEmpty) return null;
    final weight = types.where((t) => t.isBodyWeight).firstOrNull;
    return _typeMetric((weight ?? types.first).id);
  }

  Widget _chip(WidgetRef ref, String label, String metric, String? selected) =>
      ChoiceChip(
        label: Text(label),
        selected: metric == selected,
        onSelected: (_) =>
            ref.read(settingsRepoProvider).setProgressMetric(metric),
      );
}

class _RangeBar extends ConsumerWidget {
  const _RangeBar(this.period);

  final OverviewPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SegmentedButton<OverviewPeriod>(
      segments: [
        for (final p in OverviewPeriod.values)
          ButtonSegment(value: p, label: Text(p.label)),
      ],
      selected: {period},
      onSelectionChanged: (s) =>
          ref.read(settingsRepoProvider).setProgressRange(s.first.name),
    );
  }
}

/// Entries on or after the start of the shared range (all when unbounded).
List<T> _inRange<T>(
  List<T> items,
  DateTime Function(T) dateOf,
  OverviewPeriod period,
  DateTime now,
) {
  final weeks = period.weeks;
  if (weeks == null) return items;
  final from = DateTime(now.year, now.month, now.day - 7 * weeks);
  return [
    for (final i in items)
      if (!dateOf(i).isBefore(from)) i,
  ];
}

/// Latest photo per calendar day (day label -> photo).
final _photoDaysProvider = Provider<Map<String, ProgressPhoto>>((ref) {
  final photos = ref.watch(progressPhotosProvider).value ?? const [];
  final byDay = <String, ProgressPhoto>{};
  for (final p in photos) {
    byDay.putIfAbsent(formatDay(p.takenAt), () => p); // newest first
  }
  return byDay;
});

class _TypeSection extends ConsumerWidget {
  const _TypeSection({required this.type});

  final MeasurementType type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(measurementHistoryProvider(type.id)).value;
    final unit = ref.watch(weightUnitProvider).value ?? WeightUnit.kg;
    final period = ref.watch(progressRangeProvider);
    final now = ref.watch(workoutClockProvider)();
    if (history == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final ranged = _inRange(history, (m) => m.takenAt, period, now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MeasurementSeriesChart(
          title: '${type.name} (${measurementUnitLabel(type, unit)})',
          dates: [for (final m in ranged) m.takenAt],
          values: [
            for (final m in ranged) measurementToDisplay(type, m.value, unit),
          ],
          emptyText: history.isEmpty
              ? 'No history yet'
              : 'No entries in this range',
        ),
        const _HistoryHeader(),
        if (history.isEmpty) const _NoEntries('No entries yet'),
        for (final m in history.reversed)
          _HistoryTile(
            date: m.takenAt,
            text: formatMeasurement(type, m.value, unit),
            onTap: () => editMeasurementEntry(context, ref, type, m, unit),
            onDelete: () => ref.read(measurementRepoProvider).deleteEntry(m.id),
          ),
      ],
    );
  }
}

class _BodyFatSection extends ConsumerWidget {
  const _BodyFatSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final series = ref.watch(bodyFatSeriesProvider).value ?? const [];
    final profile = ref.watch(bodyProfileProvider).value;
    final period = ref.watch(progressRangeProvider);
    final now = ref.watch(workoutClockProvider)();
    final ranged = _inRange(series, (e) => e.$1, period, now);
    final needsProfile = profile?.sex == null || profile?.heightCm == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MeasurementSeriesChart(
          title: 'Body fat (%)',
          dates: [for (final e in ranged) e.$1],
          values: [for (final e in ranged) e.$2],
          emptyText: series.isEmpty
              ? 'No estimate yet'
              : 'No entries in this range',
        ),
        const _HistoryHeader(),
        if (series.isEmpty)
          _NoEntries(
            needsProfile
                ? 'Set up your body profile in Settings'
                : 'Log waist and neck on the same day',
          ),
        // Derived from other measurements: no edit, no delete.
        for (final e in series.reversed)
          _HistoryTile(date: e.$1, text: '${e.$2.toStringAsFixed(1)} %'),
      ],
    );
  }
}

class _HistoryHeader extends StatelessWidget {
  const _HistoryHeader();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            'History',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const MeasurementsScreen()),
          ),
          child: const Text('All measurements'),
        ),
      ],
    ),
  );
}

class _NoEntries extends StatelessWidget {
  const _NoEntries(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Center(child: Text(text)),
  );
}

class _HistoryTile extends ConsumerWidget {
  const _HistoryTile({
    required this.date,
    required this.text,
    this.onTap,
    this.onDelete,
  });

  final DateTime date;
  final String text;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final day = formatDay(date);
    final photo = ref.watch(_photoDaysProvider)[day];
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(text),
      subtitle: Text(formatDate(date)),
      onTap: onTap,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (photo != null)
            IconButton(
              key: Key('photo-icon-$day'),
              tooltip: 'Progress photo',
              icon: const Icon(Icons.photo_camera_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PhotoViewScreen(photo: photo),
                ),
              ),
            ),
          if (onDelete != null)
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              onPressed: onDelete,
            ),
        ],
      ),
    );
  }
}

/// First and latest front photo (any pose when there is no front photo).
class _PicturesRow extends ConsumerWidget {
  const _PicturesRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photos = ref.watch(progressPhotosProvider).value ?? const [];
    final fronts = [
      for (final p in photos)
        if (p.pose == Pose.front.name) p,
    ];
    final source = fronts.isNotEmpty ? fronts : photos; // newest first
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Progress pictures',
                style: theme.textTheme.titleMedium,
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const PhotosScreen()),
              ),
              child: const Text('See all'),
            ),
          ],
        ),
        if (source.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const Text('No progress photos yet'),
                  const SizedBox(height: 8),
                  FilledButton.tonalIcon(
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Take a photo'),
                    onPressed: () => pickProgressPhoto(context),
                  ),
                ],
              ),
            ),
          )
        else
          Row(
            children: [
              if (source.length > 1)
                Expanded(
                  child: _Picture(
                    key: const Key('pic-first'),
                    photo: source.last,
                  ),
                ),
              if (source.length > 1) const SizedBox(width: 12),
              Expanded(
                child: _Picture(
                  key: const Key('pic-latest'),
                  photo: source.first,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _Picture extends ConsumerWidget {
  const _Picture({required this.photo, super.key});

  final ProgressPhoto photo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(photoRepoProvider);
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => PhotoViewScreen(photo: photo)),
      ),
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: 3 / 4,
            child: Image.file(
              repo.fileFor(photo),
              fit: BoxFit.cover,
              width: double.infinity,
              cacheWidth: 400,
              errorBuilder: (_, _, _) => const Icon(Icons.broken_image),
            ),
          ),
          const SizedBox(height: 4),
          Text(formatDay(photo.takenAt)),
        ],
      ),
    );
  }
}
