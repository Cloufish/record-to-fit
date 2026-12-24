import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../domain/webhook.dart';
import 'settings_repo.dart';
import 'workout_repo.dart';
import 'workout_summary_loader.dart';

/// What the receiver answered.
class WebhookResponse {
  const WebhookResponse(this.status, this.body, [this.contentType]);

  final int status;
  final String body;
  final String? contentType;
}

/// Posts [body] to [url]; throws on network failure.
typedef WebhookPost = Future<WebhookResponse> Function(
  Uri url,
  Map<String, String> headers,
  String body,
);

/// The result of one delivery attempt.
class WebhookOutcome {
  const WebhookOutcome.sent(this.reply) : error = null;
  const WebhookOutcome.failed(String this.error) : reply = null;

  final String? reply;
  final String? error;

  bool get ok => error == null;
}

Future<WebhookResponse> httpPost(
  Uri url,
  Map<String, String> headers,
  String body,
) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    final req = await client.postUrl(url);
    headers.forEach(req.headers.set);
    req.add(utf8.encode(body));
    final res = await req.close().timeout(const Duration(seconds: 20));
    final text = await res
        .transform(utf8.decoder)
        .join()
        .timeout(const Duration(seconds: 20));
    return WebhookResponse(
      res.statusCode,
      text,
      res.headers.contentType?.mimeType,
    );
  } finally {
    client.close(force: true);
  }
}

/// Serialises flushes across service instances (startup and the summary
/// screen may both flush).
Future<List<WebhookOutcome>>? _flushing;

/// Delivers finished workouts to the configured webhook. Workouts are queued
/// when they finish and posted when the queue is flushed; anything that
/// cannot be delivered stays queued for the next flush.
class WebhookService {
  WebhookService(
    this._workouts,
    this._settings, {
    WebhookPost post = httpPost,
    DateTime Function() now = DateTime.now,
  }) : _post = post,
       _now = now;

  final WorkoutRepo _workouts;
  final SettingsRepo _settings;
  final WebhookPost _post;
  final DateTime Function() _now;

  /// Queues finished workout [workoutId] when the webhook is on.
  Future<void> enqueue(int workoutId) async {
    final s = await _settings.webhook();
    if (!s.ready || s.pending.contains(workoutId)) return;
    var ids = [...s.pending, workoutId];
    if (ids.length > webhookQueueLimit) {
      ids = ids.sublist(ids.length - webhookQueueLimit);
    }
    await _settings.setWebhookPending(ids);
  }

  /// Posts every queued workout, oldest first, stopping at the first
  /// failure. Returns one outcome per attempt.
  Future<List<WebhookOutcome>> flush() {
    final running = _flushing;
    if (running != null) return running.then((_) => flush());
    final f = _flush();
    _flushing = f;
    return f.whenComplete(() => _flushing = null);
  }

  Future<List<WebhookOutcome>> _flush() async {
    final outcomes = <WebhookOutcome>[];
    final s = await _settings.webhook();
    if (!s.ready || s.pending.isEmpty) return outcomes;
    final pending = [...s.pending];
    while (pending.isNotEmpty) {
      final id = pending.first;
      final body = await _payloadFor(id);
      if (body != null) {
        final outcome = await _send(s, body);
        outcomes.add(outcome);
        if (!outcome.ok) break;
      }
      pending.removeAt(0);
      await _settings.setWebhookPending(pending);
    }
    return outcomes;
  }

  /// Posts a test event to the configured address.
  Future<WebhookOutcome> sendTest() async {
    final s = await _settings.webhook();
    if (webhookUri(s.url) == null) {
      return const WebhookOutcome.failed('Enter an http or https address.');
    }
    return _send(s, jsonEncode(testPayload(_now())));
  }

  Future<String?> _payloadFor(int id) async {
    final w = await _workouts.byId(id);
    if (w == null || w.finishedAt == null) return null;
    final summary = await loadWorkoutSummary(_workouts, id);
    if (summary == null) return null;
    return jsonEncode(
      workoutFinishedPayload(
        workout: w,
        summary: summary,
        sets: await _workouts.setsWithExercisesFor(id),
        sentAt: _now(),
      ),
    );
  }

  Future<WebhookOutcome> _send(WebhookSettings s, String body) async {
    final uri = webhookUri(s.url)!;
    final WebhookOutcome outcome;
    try {
      final res = await _post(uri, {
        'content-type': 'application/json; charset=utf-8',
        'user-agent': 'record-to-fit',
        if (s.secret != null) 'x-webhook-secret': s.secret!,
      }, body);
      outcome = res.status >= 200 && res.status < 300
          ? WebhookOutcome.sent(webhookReply(res.body, res.contentType))
          : WebhookOutcome.failed('The server answered ${res.status}.');
    } on TimeoutException {
      return _failed('The server did not answer in time.');
    } on SocketException catch (e) {
      return _failed('Could not connect: ${e.message}');
    } on HandshakeException {
      return _failed('The secure connection failed.');
    } on HttpException catch (e) {
      return _failed(e.message);
    } on Exception catch (e) {
      return _failed('$e');
    }
    if (outcome.ok) {
      await _settings.recordWebhookSuccess(_now(), outcome.reply);
    } else {
      await _settings.recordWebhookError(outcome.error!);
    }
    return outcome;
  }

  Future<WebhookOutcome> _failed(String message) async {
    await _settings.recordWebhookError(message);
    return WebhookOutcome.failed(message);
  }
}
