import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db.dart';
import '../../data/providers.dart';
import '../../domain/units.dart';
import '../common/labels.dart';
import '../workout/workout_providers.dart';
import 'measurement_format.dart';
import 'measurement_providers.dart';
import '../common/insets.dart';

String _short(DateTime d) => '${d.day}/${d.month}';

/// Asks for a new value and date for [m] and saves the change.
Future<void> editMeasurementEntry(
  BuildContext context,
  WidgetRef ref,
  MeasurementType type,
  Measurement m,
  WeightUnit unit,
) async {
  final result = await showDialog<(double, DateTime)>(
    context: context,
    builder: (_) => EditEntryDialog(type: type, entry: m, unit: unit),
  );
  if (result != null) {
    await ref
        .read(measurementRepoProvider)
        .updateEntry(
          m.id,
          value: measurementToStored(type, result.$1, unit),
          at: result.$2,
        );
  }
}

/// A titled card with the line chart of one series, or a short text when
/// there are fewer than two points.
class MeasurementSeriesChart extends StatelessWidget {
  const MeasurementSeriesChart({
    required this.title,
    required this.dates,
    required this.values,
    required this.emptyText,
    super.key,
  });

  final String title;
  final List<DateTime> dates;
  final List<double> values;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleSmall),
            const SizedBox(height: 12),
            if (dates.length < 2)
              SizedBox(
                height: 80,
                child: Center(
                  child: Text(
                    dates.isEmpty
                        ? emptyText
                        : '${formatNumber(values.single)} '
                              '(${_short(dates.single)})',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              )
            else
              SizedBox(
                height: 200,
                child: MeasurementLine(
                  dates: dates,
                  values: values,
                  color: theme.colorScheme.primary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class MeasurementChartScreen extends ConsumerWidget {
  const MeasurementChartScreen({required this.typeId, super.key});

  final int typeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = ref
        .watch(allMeasurementTypesProvider)
        .value
        ?.where((t) => t.id == typeId)
        .firstOrNull;
    final history = ref.watch(measurementHistoryProvider(typeId)).value;
    final unitAsync = ref.watch(weightUnitProvider);
    if (type == null || history == null || !unitAsync.hasValue) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final unit = unitAsync.requireValue;
    return Scaffold(
      appBar: AppBar(title: Text(type.name)),
      body: ListView(
        padding: withBottomInset(context, const EdgeInsets.all(12)),
        children: [
          MeasurementSeriesChart(
            title: '${type.name} (${measurementUnitLabel(type, unit)})',
            dates: [for (final m in history) m.takenAt],
            values: [
              for (final m in history)
                measurementToDisplay(type, m.value, unit),
            ],
            emptyText: 'No history yet',
          ),
          for (final m in history.reversed)
            ListTile(
              title: Text(formatMeasurement(type, m.value, unit)),
              subtitle: Text(formatDate(m.takenAt)),
              onTap: () => editMeasurementEntry(context, ref, type, m, unit),
              trailing: IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline),
                onPressed: () =>
                    ref.read(measurementRepoProvider).deleteEntry(m.id),
              ),
            ),
        ],
      ),
    );
  }
}

/// Read-only chart of the estimated body fat.
class BodyFatChartScreen extends ConsumerWidget {
  const BodyFatChartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final series = ref.watch(bodyFatSeriesProvider).value ?? const [];
    return Scaffold(
      appBar: AppBar(title: const Text('Body fat (est.)')),
      body: ListView(
        padding: withBottomInset(context, const EdgeInsets.all(12)),
        children: [
          MeasurementSeriesChart(
            title: 'Body fat (%)',
            dates: [for (final e in series) e.$1],
            values: [for (final e in series) e.$2],
            emptyText: 'No estimate yet',
          ),
          for (final e in series.reversed)
            ListTile(
              title: Text('${e.$2.toStringAsFixed(1)} %'),
              subtitle: Text(formatDate(e.$1)),
            ),
        ],
      ),
    );
  }
}

class MeasurementLine extends StatelessWidget {
  const MeasurementLine({
    required this.dates,
    required this.values,
    required this.color,
    super.key,
  });

  final List<DateTime> dates;
  final List<double> values;
  final Color color;

  @override
  Widget build(BuildContext context) {
    double x(DateTime d) => d.millisecondsSinceEpoch / 86400000.0;
    var minX = x(dates.first), maxX = x(dates.last);
    if (maxX - minX < 1) {
      // Entries on the same day: widen so the domain is never zero-width.
      minX -= 1;
      maxX += 1;
    }
    final minY = values.reduce((a, b) => a < b ? a : b);
    final maxY = values.reduce((a, b) => a > b ? a : b);
    final pad = (maxY - minY) == 0 ? 1.0 : (maxY - minY) * 0.15;
    final span = maxX - minX;
    return LineChart(
      LineChartData(
        minX: minX,
        maxX: maxX,
        // Date ticks count from the first entry: first, middle and last.
        baselineX: minX,
        minY: minY - pad,
        maxY: maxY + pad,
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 48,
              // The padded ends are uneven (79.15) and sit on top of the
              // nearest round tick, so only the round ones are shown.
              getTitlesWidget: (v, meta) => v == meta.min || v == meta.max
                  ? const SizedBox.shrink()
                  : SideTitleWidget(
                      meta: meta,
                      child: Text(
                        meta.formattedValue,
                        style: const TextStyle(fontSize: 10),
                      ),
                    ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: span / 2,
              reservedSize: 28,
              getTitlesWidget: (v, meta) => SideTitleWidget(
                meta: meta,
                fitInside: SideTitleFitInsideData.fromTitleMeta(meta),
                child: Text(
                  _short(
                    DateTime.fromMillisecondsSinceEpoch((v * 86400000).round()),
                  ),
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (spots) => [
              for (final s in spots)
                LineTooltipItem(
                  '${_short(dates[s.spotIndex])}: '
                  '${formatNumber(values[s.spotIndex])}',
                  const TextStyle(fontWeight: FontWeight.w600),
                ),
            ],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (var i = 0; i < dates.length; i++)
                FlSpot(x(dates[i]), values[i]),
            ],
            color: color,
            barWidth: 3,
            dotData: const FlDotData(show: true),
          ),
        ],
      ),
    );
  }
}

class EditEntryDialog extends StatefulWidget {
  const EditEntryDialog({
    required this.type,
    required this.entry,
    required this.unit,
    super.key,
  });

  final MeasurementType type;
  final Measurement entry;
  final WeightUnit unit;

  @override
  State<EditEntryDialog> createState() => _EditEntryDialogState();
}

class _EditEntryDialogState extends State<EditEntryDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: formatNumber(
      measurementToDisplay(widget.type, widget.entry.value, widget.unit),
    ),
  );
  late DateTime _date = widget.entry.takenAt;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (d != null) setState(() => _date = d);
  }

  void _save() {
    final v = double.tryParse(_controller.text.trim().replaceAll(',', '.'));
    if (v == null || v <= 0) return;
    Navigator.of(context).pop((v, _date));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Edit ${widget.type.name}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: measurementUnitLabel(widget.type, widget.unit),
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Date'),
            trailing: Text(formatDate(_date)),
            onTap: _pickDate,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
