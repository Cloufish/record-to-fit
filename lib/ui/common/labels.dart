import '../../domain/muscles.dart';
import '../../domain/set_type.dart';

String setTypeLabel(SetType t) => switch (t) {
  SetType.weightReps => 'Weight x reps',
  SetType.bodyweightReps => 'Bodyweight reps',
  SetType.assisted => 'Assisted (weight x reps)',
  SetType.timed => 'Timed',
};

String capitalize(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

String muscleLabel(Muscle m) => capitalize(m.dbName);

/// Equipment values used by free-exercise-db, plus `other` for missing.
const equipmentOptions = [
  'barbell',
  'dumbbell',
  'body only',
  'machine',
  'cable',
  'kettlebells',
  'bands',
  'e-z curl bar',
  'exercise ball',
  'medicine ball',
  'foam roll',
  'other',
];

String formatDateTime(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}';
}

String formatDate(DateTime t) => formatDateTime(t).substring(0, 10);

/// "1 exercise", "6 exercises".
String exerciseCountLabel(int n) => n == 1 ? '1 exercise' : '$n exercises';

const _weekdayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const _monthNamesLong = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// "Tuesday 23 December, 18:00"; the year is added when it is not [now]'s.
String longDateTime(DateTime t, DateTime now) {
  final year = t.year == now.year ? '' : ' ${t.year}';
  final time =
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  return '${_weekdayNames[t.weekday - 1]} ${t.day} '
      '${_monthNamesLong[t.month - 1]}$year, $time';
}
