import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/domain/set_type.dart';

void main() {
  test('default set types', () {
    expect(defaultSetTypeFor(name: 'Plank', equipment: 'body only'), SetType.timed);
    expect(
      defaultSetTypeFor(name: 'Rowing Machine', equipment: 'machine', category: 'cardio'),
      SetType.timed,
    );
    expect(
      defaultSetTypeFor(name: 'Jumping Jacks', equipment: 'body only', category: 'cardio'),
      SetType.timed,
    );
    expect(defaultSetTypeFor(name: 'Wall Sit Hold', equipment: null), SetType.timed);
    expect(defaultSetTypeFor(name: 'Band Assisted Pull-Up', equipment: 'bands'), SetType.assisted);
    expect(defaultSetTypeFor(name: 'Pushups', equipment: 'body only'), SetType.bodyweightReps);
    expect(defaultSetTypeFor(name: 'Barbell Bench Press', equipment: 'barbell'), SetType.weightReps);
  });
}
