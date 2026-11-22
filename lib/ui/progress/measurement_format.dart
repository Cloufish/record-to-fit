import '../../data/db.dart';
import '../../domain/units.dart';

/// Body weight is stored in kg and shown in the user's unit; the rest are cm.
String measurementUnitLabel(MeasurementType t, WeightUnit unit) =>
    t.isBodyWeight ? unit.name : t.unit;

double measurementToDisplay(
  MeasurementType t,
  double stored,
  WeightUnit unit,
) => t.isBodyWeight ? toDisplay(stored, unit) : stored;

double measurementToStored(MeasurementType t, double shown, WeightUnit unit) =>
    t.isBodyWeight ? toKg(shown, unit) : shown;

String formatNumber(double v) {
  final s = v.toStringAsFixed(1);
  return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
}

String formatMeasurement(MeasurementType t, double stored, WeightUnit unit) =>
    '${formatNumber(measurementToDisplay(t, stored, unit))} '
    '${measurementUnitLabel(t, unit)}';
