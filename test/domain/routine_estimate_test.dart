import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/domain/routine_estimate.dart';

void main() {
  const bench = EstimateItem(sets: 4, restSeconds: 120);
  const curl = EstimateItem(sets: 3, restSeconds: 90);

  test('single item: last set has no rest', () {
    expect(estimateRoutineSeconds([bench], setSeconds: 30), 480);
    expect(formatEstimate(480), '≈ 8 min');
  });

  test('two items: 870 s rounds 14.5 up to 15 min', () {
    expect(estimateRoutineSeconds([bench, curl], setSeconds: 30), 870);
    expect(formatEstimate(870), '≈ 15 min');
  });

  test('timed item uses its own seconds', () {
    const plank = EstimateItem(sets: 1, timedSeconds: 600, restSeconds: 60);
    expect(estimateRoutineSeconds([plank], setSeconds: 30), 600);
  });

  test('custom setSeconds', () {
    expect(estimateRoutineSeconds([bench], setSeconds: 45), 4 * 45 + 3 * 120);
  });

  test('empty has no estimate', () {
    expect(estimateRoutineSeconds([], setSeconds: 30), isNull);
  });

  test('format over an hour', () {
    expect(formatEstimate(3900), '≈ 1 h 05 min');
    expect(formatEstimate(7200), '≈ 2 h 00 min');
  });
}
