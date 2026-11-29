import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/domain/body_fat.dart';

double _log10(double x) => log(x) / ln10;
double _in(double cm) => cm / 2.54;

double _male(double h, double w, double n) =>
    86.010 * _log10(_in(w) - _in(n)) - 70.041 * _log10(_in(h)) + 36.76;

double _female(double h, double w, double n, double hip) =>
    163.205 * _log10(_in(w) + _in(hip) - _in(n)) -
    97.684 * _log10(_in(h)) -
    78.387;

void main() {
  test('male Navy formula matches the inch-based reference', () {
    final got = navyBodyFat(
      sex: Sex.male,
      heightCm: 178,
      waistCm: 86,
      neckCm: 38,
    );
    expect(got, closeTo(_male(178, 86, 38), 0.01));
  });

  test('female Navy formula matches the inch-based reference', () {
    final got = navyBodyFat(
      sex: Sex.female,
      heightCm: 165,
      waistCm: 71,
      neckCm: 34,
      hipCm: 97,
    );
    expect(got, closeTo(_female(165, 71, 34, 97), 0.01));
  });

  test('waist at or below neck gives no estimate', () {
    expect(
      navyBodyFat(sex: Sex.male, heightCm: 178, waistCm: 38, neckCm: 38),
      isNull,
    );
    expect(
      navyBodyFat(sex: Sex.male, heightCm: 178, waistCm: 30, neckCm: 38),
      isNull,
    );
  });

  test('female needs hips; non-positive inputs give no estimate', () {
    expect(
      navyBodyFat(sex: Sex.female, heightCm: 165, waistCm: 71, neckCm: 34),
      isNull,
    );
    expect(
      navyBodyFat(sex: Sex.male, heightCm: 0, waistCm: 86, neckCm: 38),
      isNull,
    );
  });

  test('result is clamped to 2-60', () {
    // Tiny waist-neck difference -> formula goes far below 2.
    expect(
      navyBodyFat(sex: Sex.male, heightCm: 200, waistCm: 38.5, neckCm: 38),
      2,
    );
    // Huge waist -> far above 60.
    expect(
      navyBodyFat(sex: Sex.male, heightCm: 150, waistCm: 300, neckCm: 30),
      60,
    );
  });
}
