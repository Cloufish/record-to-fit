import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';

void main() {
  const c = DateOnlyConverter();

  test('stores only the calendar date, whatever the time of day', () {
    expect(c.toSql(DateTime(2026, 3, 5)), '2026-03-05');
    expect(c.toSql(DateTime(2026, 3, 5, 23, 59, 59)), '2026-03-05');
    expect(c.toSql(DateTime.utc(2026, 3, 5, 12)), '2026-03-05');
  });

  test('reads back local midnight of the same y/m/d', () {
    final back = c.fromSql('2026-03-05');
    expect(back, DateTime(2026, 3, 5));
    expect(back.isUtc, isFalse);
  });

  test('round trip is independent of the stored value being an instant', () {
    // A midnight written under another offset would be a different instant;
    // the text form cannot shift.
    for (final d in [DateTime(2026, 1, 1), DateTime(2026, 12, 31, 23, 30)]) {
      final back = c.fromSql(c.toSql(d));
      expect((back.year, back.month, back.day), (d.year, d.month, d.day));
    }
    expect(c.fromSql('0999-01-02'), DateTime(999, 1, 2));
  });
}
