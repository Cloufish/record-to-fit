import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/domain/routine_estimate.dart';

void main() {
  const bench = EstimateItem(sets: 4, restSeconds: 120);
  const curl = EstimateItem(sets: 3, restSeconds: 90);

  test('single item: last set has no rest', () {
    expect(estimateRoutineSeconds([bench], setSeconds: 30), 480);
    expect(formatEstimate(480), '≈ 8 min');
  });

  test('two items: 930 s with one changeover rounds 15.5 up to 16 min', () {
    expect(estimateRoutineSeconds([bench, curl], setSeconds: 30), 930);
    expect(formatEstimate(930), '≈ 16 min');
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

  test('changeover adds 60 s per exercise change', () {
    const a = EstimateItem(sets: 1, restSeconds: 0);
    expect(estimateRoutineSeconds([a, a, a], setSeconds: 30), 3 * 30 + 120);
  });

  test('own ratios scale the base by their median', () {
    final e = learnedEstimate(7740, [1.4, 1.46, 1.5], [2.0]);
    expect(e.seconds, (7740 * 1.46).round());
    expect(e.source, EstimateSource.own);
    expect(e.samples, 3);
    expect(
      estimateLabel(e.source, e.samples),
      '· based on your last 3 workouts',
    );
  });

  test('even count uses the mean of the middle two', () {
    expect(learnedEstimate(1000, [1.0, 1.2], []).seconds, 1100);
  });

  test('pooled ratios are the fallback without own ones', () {
    final e = learnedEstimate(1000, [], [1.2, 1.4, 1.1]);
    expect(e.seconds, 1200);
    expect(e.source, EstimateSource.others);
    expect(
      estimateLabel(e.source, e.samples),
      '· based on your other workouts',
    );
  });

  test('no ratios leave the base and no label', () {
    final e = learnedEstimate(1000, [], []);
    expect(e.seconds, 1000);
    expect(e.source, EstimateSource.none);
    expect(estimateLabel(e.source, e.samples), '');
  });

  test('pushRatio ignores 3.4 and 0.3 and keeps the last 5', () {
    expect(pushRatio([1.0], 3.4), [1.0]);
    expect(pushRatio([1.0], 0.3), [1.0]);
    var l = <double>[];
    for (final r in [1.1, 1.2, 1.3, 1.4, 1.5, 1.6]) {
      l = pushRatio(l, r);
    }
    expect(l, [1.2, 1.3, 1.4, 1.5, 1.6]);
  });
}
