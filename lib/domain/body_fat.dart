import 'dart:math';

enum Sex { male, female }

/// Which measurement type plays each role in the body fat axis. A null role
/// is unassigned. [bodyFat] is a directly entered body fat %.
class MeasurementRoles {
  const MeasurementRoles({this.waist, this.hips, this.neck, this.bodyFat});

  final int? waist;
  final int? hips;
  final int? neck;
  final int? bodyFat;

  @override
  bool operator ==(Object other) =>
      other is MeasurementRoles &&
      other.waist == waist &&
      other.hips == hips &&
      other.neck == neck &&
      other.bodyFat == bodyFat;

  @override
  int get hashCode => Object.hash(waist, hips, neck, bodyFat);
}

const _cmPerInch = 2.54;

double _log10(double x) => log(x) / ln10;

/// US Navy body fat estimate in percent, clamped to 2-60, from tape
/// measurements in cm. Null when an input is missing or non-positive, or the
/// waist is not larger than the neck.
double? navyBodyFat({
  required Sex sex,
  required double heightCm,
  required double waistCm,
  required double neckCm,
  double? hipCm,
}) {
  if (heightCm <= 0 || waistCm <= 0 || neckCm <= 0) return null;
  if (waistCm <= neckCm) return null;
  final height = heightCm / _cmPerInch;
  final waist = waistCm / _cmPerInch;
  final neck = neckCm / _cmPerInch;
  final double pct;
  switch (sex) {
    case Sex.male:
      pct = 86.010 * _log10(waist - neck) - 70.041 * _log10(height) + 36.76;
    case Sex.female:
      if (hipCm == null || hipCm <= 0) return null;
      final hip = hipCm / _cmPerInch;
      pct =
          163.205 * _log10(waist + hip - neck) -
          97.684 * _log10(height) -
          78.387;
  }
  return pct.clamp(2.0, 60.0);
}
