import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/domain/routine_colors.dart';

void main() {
  test('palette has 8 unique colours', () {
    expect(routineColors.length, 8);
    expect(routineColors.toSet().length, 8);
  });

  test('autoColorIndex picks the lowest unused index', () {
    expect(autoColorIndex({}), 0);
    expect(autoColorIndex({0, 1}), 2);
    expect(autoColorIndex({0, 2}), 1);
    expect(autoColorIndex({1}), 0);
  });

  test('autoColorIndex wraps when every colour is used', () {
    expect(autoColorIndex({0, 1, 2, 3, 4, 5, 6, 7}), 0);
  });

  test('trained fallback is green and legible under a white tick', () {
    expect(trainedFallbackColor.g, greaterThan(trainedFallbackColor.r));
    expect(trainedFallbackColor.g, greaterThan(trainedFallbackColor.b));
    expect(trainedFallbackColor.computeLuminance(), lessThan(0.25));
  });

  test('routineColorAt wraps out-of-range indexes', () {
    expect(routineColorAt(8), routineColors[0]);
    expect(routineColorAt(-1), routineColors[7]);
  });
}
