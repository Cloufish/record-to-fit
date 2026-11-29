enum WeightUnit { kg, lb }

const double _kgPerLb = 0.45359237;

double toDisplay(double kg, WeightUnit u) =>
    u == WeightUnit.kg ? kg : kg / _kgPerLb;

double toKg(double value, WeightUnit u) =>
    u == WeightUnit.kg ? value : value * _kgPerLb;

/// Whole-number weight with a space between thousands: "21 624 kg".
String formatVolume(double kg, WeightUnit u) {
  final digits = toDisplay(kg, u).round().abs().toString();
  final grouped = digits.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ' ',
  );
  return '$grouped ${u.name}';
}

String formatWeight(double kg, WeightUnit u) {
  final v = toDisplay(kg, u);
  var s = v.toStringAsFixed(1);
  if (s.endsWith('.0')) s = s.substring(0, s.length - 2);
  return '$s ${u.name}';
}
