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

String _short(DateTime d) => '${d.day}/${d.month}';

class MeasurementChartScreen extends ConsumerWidget {
  const MeasurementChartScreen({required this.typeId, super.key});

  final int typeId;

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    MeasurementType type,
    Measurement m,
    WeightUnit unit,
  ) async {
    final controller = TextEditingController(
      text: formatNumber(measurementToDisplay(type, m.value, unit)),
    );
    var date = m.takenAt;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('Edit ${type.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: measurementUnitLabel(type, unit),
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Date'),
                trailing: Text(formatDate(date)),
                onTap: () async {
                  final d = await showDatePicker(
                    context: ctx,
                    initialDate: date,
                    firstDate: DateTime(2000),
                    lastDate: DateTime.now(),
                  );
                  if (d != null) setState(() => date = d);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    final v = double.tryParse(controller.text.trim().replaceAll(',', '.'));
    controller.dispose();
    if (saved == true && v != null && v > 0) {
      await ref
          .read(measurementRepoProvider)
          .updateEntry(
            m.id,
            value: measurementToStored(type, v, unit),
            at: date,
          );
    }
  }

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
    final theme = Theme.of(context);
    final shown = [
      for (final m in history) measurementToDisplay(type, m.value, unit),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(type.name)),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${type.name} (${measurementUnitLabel(type, unit)})',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 12),
                  if (history.isEmpty)
                    const SizedBox(
                      height: 80,
                      child: Center(child: Text('No history yet')),
                    )
                  else if (history.length == 1)
                    SizedBox(
                      height: 80,
                      child: Center(
                        child: Text(
                          '${formatNumber(shown.single)} '
                          '(${_short(history.single.takenAt)})',
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                    )
                  else
                    SizedBox(
                      height: 200,
                      child: _MeasurementLine(
                        dates: [for (final m in history) m.takenAt],
                        values: shown,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                ],
              ),
            ),
          ),
          for (final m in history.reversed)
            ListTile(
              title: Text(formatMeasurement(type, m.value, unit)),
              subtitle: Text(formatDate(m.takenAt)),
              onTap: () => _edit(context, ref, type, m, unit),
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

class _MeasurementLine extends StatelessWidget {
  const _MeasurementLine({
    required this.dates,
    required this.values,
    required this.color,
  });

  final List<DateTime> dates;
  final List<double> values;
  final Color color;

  @override
  Widget build(BuildContext context) {
    double x(DateTime d) => d.millisecondsSinceEpoch / 86400000.0;
    final minX = x(dates.first), maxX = x(dates.last);
    final minY = values.reduce((a, b) => a < b ? a : b);
    final maxY = values.reduce((a, b) => a > b ? a : b);
    final pad = (maxY - minY) == 0 ? 1.0 : (maxY - minY) * 0.15;
    final span = (maxX - minX) <= 0 ? 1.0 : (maxX - minX);
    return LineChart(
      LineChartData(
        minX: minX,
        maxX: maxX,
        minY: minY - pad,
        maxY: maxY + pad,
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: true, reservedSize: 40),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: span / 2,
              reservedSize: 28,
              getTitlesWidget: (v, meta) => SideTitleWidget(
                meta: meta,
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
