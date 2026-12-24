import 'dart:convert';

import '../data/db.dart' show Exercise, Workout, WorkoutSet;
import 'workout_summary.dart';

/// Where finished workouts are posted (an n8n Webhook node, for example).
class WebhookSettings {
  const WebhookSettings({
    this.enabled = false,
    this.url,
    this.secret,
    this.pending = const [],
    this.lastSentAt,
    this.lastError,
    this.lastReply,
  });

  final bool enabled;
  final String? url;

  /// Sent as the X-Webhook-Secret header when set.
  final String? secret;

  /// Finished workouts still waiting to be delivered, oldest first.
  final List<int> pending;
  final DateTime? lastSentAt;
  final String? lastError;
  final String? lastReply;

  bool get ready => enabled && webhookUri(url) != null;

  @override
  bool operator ==(Object other) =>
      other is WebhookSettings &&
      other.enabled == enabled &&
      other.url == url &&
      other.secret == secret &&
      other.pending.join(',') == pending.join(',') &&
      other.lastSentAt == lastSentAt &&
      other.lastError == lastError &&
      other.lastReply == lastReply;

  @override
  int get hashCode => Object.hash(
    enabled,
    url,
    secret,
    pending.join(','),
    lastSentAt,
    lastError,
    lastReply,
  );
}

/// [raw] as an http(s) URL with a host, or null.
Uri? webhookUri(String? raw) {
  final u = Uri.tryParse(raw?.trim() ?? '');
  if (u == null || !(u.scheme == 'https' || u.scheme == 'http')) return null;
  if (u.host.isEmpty) return null;
  return u;
}

/// Most queued workouts kept; older ones are dropped when the endpoint has
/// been unreachable for a long time.
const webhookQueueLimit = 20;

Map<String, Object?> _set(WorkoutSet s) => {
  'type': s.setType.name,
  'weightKg': s.weightKg,
  'reps': s.reps,
  'seconds': s.seconds,
  'rpe': s.rpe,
  'warmup': s.isWarmup,
  'completedAt': s.completedAt.toIso8601String(),
};

/// The JSON body posted when [workout] is finished.
Map<String, Object?> workoutFinishedPayload({
  required Workout workout,
  required WorkoutSummary summary,
  required List<(WorkoutSet, Exercise)> sets,
  required DateTime sentAt,
}) {
  final byExercise = <String, (Exercise, List<WorkoutSet>)>{};
  for (final (s, e) in sets) {
    byExercise
        .putIfAbsent('${s.exerciseOrder}|${e.id}', () => (e, []))
        .$2
        .add(s);
  }
  return {
    'event': 'workout.finished',
    'source': 'record-to-fit',
    'sentAt': sentAt.toIso8601String(),
    'workout': {
      'id': workout.id,
      'title': summary.title,
      'routine': workout.routineName,
      'startedAt': workout.startedAt.toIso8601String(),
      'finishedAt': workout.finishedAt?.toIso8601String(),
      'durationMinutes': summary.duration.inMinutes,
      'workingSets': summary.workingSets,
      'volumeKg': summary.volumeKg.round(),
      'volumeChangeKg': summary.volumeChangeKg?.round(),
      'note': summary.note,
      'records': [
        for (final r in summary.records)
          {'exercise': r.exerciseName, 'title': r.title, 'value': r.value},
      ],
      'exercises': [
        for (final (e, list) in byExercise.values)
          {
            'id': e.id,
            'name': e.name,
            'sets': [for (final s in list) _set(s)],
          },
      ],
    },
  };
}

/// The body posted by "Send test".
Map<String, Object?> testPayload(DateTime sentAt) => {
  'event': 'test',
  'source': 'record-to-fit',
  'sentAt': sentAt.toIso8601String(),
};

/// A short message from the receiver to show in the app: the `reply` or
/// `message` field of a JSON object, or a plain-text body. n8n's automatic
/// "Workflow was started" acknowledgement is not a message.
String? webhookReply(String body, String? contentType) {
  final text = body.trim();
  if (text.isEmpty) return null;
  String? found;
  if (text.startsWith('{')) {
    try {
      final json = jsonDecode(text);
      if (json is Map) {
        final v = json['reply'] ?? json['message'];
        if (v is String) found = v.trim();
      }
    } on FormatException {
      return null;
    }
  } else if ((contentType ?? '').startsWith('text/plain')) {
    found = text;
  }
  if (found == null || found.isEmpty) return null;
  if (found == 'Workflow was started') return null;
  return found.length > 300 ? '${found.substring(0, 299)}…' : found;
}
