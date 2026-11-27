/// "45 s" below a minute, "m:ss" from 60 s, "h:mm:ss" from an hour.
String formatDuration(int seconds) {
  if (seconds < 60) return '$seconds s';
  String two(int v) => v.toString().padLeft(2, '0');
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  final s = seconds % 60;
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '$m:${two(s)}';
}
