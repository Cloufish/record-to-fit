import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/data/webhook_service.dart';
import 'package:record_to_fit/data/workout_repo.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/domain/webhook.dart';

void main() {
  late AppDatabase db;
  late WorkoutRepo workouts;
  late SettingsRepo settings;
  final now = DateTime(2026, 12, 24, 19);
  final calls = <(Uri, Map<String, String>, Map<String, Object?>)>[];
  late Future<WebhookResponse> Function() answer;

  Future<WebhookResponse> post(
    Uri url,
    Map<String, String> headers,
    String body,
  ) {
    calls.add((url, headers, jsonDecode(body) as Map<String, Object?>));
    return answer();
  }

  WebhookService service() =>
      WebhookService(workouts, settings, post: post, now: () => now);

  setUp(() async {
    db = AppDatabase.forTesting();
    workouts = WorkoutRepo(db);
    settings = SettingsRepo(db);
    calls.clear();
    answer = () async => const WebhookResponse(200, '');
    await db
        .into(db.exercises)
        .insert(
          ExercisesCompanion.insert(
            id: 'bench',
            name: 'Bench Press',
            category: 'strength',
            primaryMuscles: const ['chest'],
            secondaryMuscles: const [],
            instructions: const [],
            images: const [],
            setType: SetType.weightReps,
            isCustom: false,
          ),
        );
  });
  tearDown(() => db.close());

  Future<int> workout(DateTime start, {String? note}) async {
    final id = await db
        .into(db.workouts)
        .insert(
          WorkoutsCompanion.insert(
            routineName: const Value('Push'),
            startedAt: start,
            finishedAt: Value(start.add(const Duration(minutes: 45))),
            note: Value(note),
          ),
        );
    for (var i = 0; i < 2; i++) {
      await db
          .into(db.workoutSets)
          .insert(
            WorkoutSetsCompanion.insert(
              workoutId: id,
              exerciseId: 'bench',
              exerciseOrder: 0,
              setIndex: i,
              setType: SetType.weightReps,
              weightKg: const Value(60),
              reps: const Value(8),
              isWarmup: Value(i == 0),
              completedAt: start.add(Duration(minutes: i * 3)),
            ),
          );
    }
    return id;
  }

  Future<void> configure({String? secret}) async {
    await settings.setWebhookTarget(
      url: ' https://n8n.example.com/webhook/gym ',
      secret: secret ?? '',
    );
    await settings.setWebhookEnabled(true);
  }

  test('nothing is queued while the webhook is off', () async {
    final id = await workout(DateTime(2026, 12, 24, 18));
    await service().enqueue(id);
    expect((await settings.webhook()).pending, isEmpty);
    await settings.setWebhookEnabled(true); // still no address
    await service().enqueue(id);
    expect((await settings.webhook()).pending, isEmpty);
  });

  test('a finished workout is posted with its sets, note and secret', () async {
    await configure(secret: 's3cret');
    final id = await workout(DateTime(2026, 12, 24, 18), note: 'Felt good');
    await service().enqueue(id);
    await service().enqueue(id); // once only
    expect((await settings.webhook()).pending, [id]);

    answer = () async =>
        const WebhookResponse(200, '{"reply":"Nice one!"}', 'application/json');
    final outcomes = await service().flush();
    expect(outcomes.single.ok, isTrue);
    expect(outcomes.single.reply, 'Nice one!');

    final (url, headers, body) = calls.single;
    expect(url.toString(), 'https://n8n.example.com/webhook/gym');
    expect(headers['x-webhook-secret'], 's3cret');
    expect(body['event'], 'workout.finished');
    final w = body['workout']! as Map<String, Object?>;
    expect(w['id'], id);
    expect(w['title'], 'Push');
    expect(w['note'], 'Felt good');
    expect(w['durationMinutes'], 45);
    expect(w['workingSets'], 1);
    expect(w['volumeKg'], 480);
    final ex = (w['exercises']! as List).single as Map<String, Object?>;
    expect(ex['name'], 'Bench Press');
    final sets = ex['sets']! as List;
    expect(sets, hasLength(2));
    expect((sets.first as Map)['warmup'], isTrue);

    final s = await settings.webhook();
    expect(s.pending, isEmpty);
    expect(s.lastReply, 'Nice one!');
    expect(s.lastSentAt, now);
    expect(s.lastError, isNull);
  });

  test('failures keep the queue and stop at the first one', () async {
    await configure();
    final a = await workout(DateTime(2026, 12, 23, 18));
    final b = await workout(DateTime(2026, 12, 24, 18));
    await service().enqueue(a);
    await service().enqueue(b);

    answer = () async => const WebhookResponse(500, 'boom');
    var outcomes = await service().flush();
    expect(outcomes.single.ok, isFalse);
    expect(calls, hasLength(1));
    var s = await settings.webhook();
    expect(s.pending, [a, b]);
    expect(s.lastError, 'The server answered 500.');

    answer = () => throw const SocketException('Network is unreachable');
    outcomes = await service().flush();
    expect((await settings.webhook()).lastError, contains('unreachable'));

    answer = () async => const WebhookResponse(204, '');
    calls.clear();
    outcomes = await service().flush();
    expect(outcomes, hasLength(2));
    expect([for (final c in calls) (c.$3['workout']! as Map)['id']], [a, b]);
    s = await settings.webhook();
    expect(s.pending, isEmpty);
    expect(s.lastError, isNull);
  });

  test('deleted workouts drop out of the queue unsent', () async {
    await configure();
    final id = await workout(DateTime(2026, 12, 24, 18));
    await service().enqueue(id);
    await workouts.discard(id);
    expect(await service().flush(), isEmpty);
    expect(calls, isEmpty);
    expect((await settings.webhook()).pending, isEmpty);
  });

  test('concurrent flushes post each workout once', () async {
    await configure();
    await service().enqueue(await workout(DateTime(2026, 12, 24, 18)));
    await Future.wait([service().flush(), service().flush()]);
    expect(calls, hasLength(1));
  });

  test('the queue keeps the newest workouts', () async {
    await configure();
    for (var i = 1; i <= webhookQueueLimit + 3; i++) {
      await service().enqueue(
        await workout(DateTime(2026, 11, 1).add(Duration(days: i))),
      );
    }
    final pending = (await settings.webhook()).pending;
    expect(pending, hasLength(webhookQueueLimit));
    expect(pending.first, 4);
  });

  test('send test posts a test event', () async {
    expect(
      (await service().sendTest()).error,
      'Enter an http or https address.',
    );
    await configure();
    answer = () async =>
        const WebhookResponse(200, 'Got it', 'text/plain; charset=utf-8');
    final outcome = await service().sendTest();
    expect(outcome.reply, 'Got it');
    expect(calls.single.$3['event'], 'test');
  });

  group('reply', () {
    test('reply or message from JSON, plain text, nothing else', () {
      expect(webhookReply('{"reply":" Hi "}', 'application/json'), 'Hi');
      expect(webhookReply('{"message":"Logged"}', null), 'Logged');
      expect(webhookReply('{"message":"Workflow was started"}', null), isNull);
      expect(webhookReply('{"ok":true}', 'application/json'), isNull);
      expect(webhookReply('Thanks', 'text/plain'), 'Thanks');
      expect(webhookReply('<html>', 'text/html'), isNull);
      expect(webhookReply('{broken', 'application/json'), isNull);
      expect(webhookReply('', 'text/plain'), isNull);
      expect(webhookReply('x' * 400, 'text/plain')!.length, 300);
    });

    test('addresses must be http or https with a host', () {
      expect(webhookUri('https://n8n.local/webhook/x'), isNotNull);
      expect(webhookUri(' http://192.168.1.5:5678/webhook/x '), isNotNull);
      expect(webhookUri('ftp://x'), isNull);
      expect(webhookUri('n8n.local/webhook'), isNull);
      expect(webhookUri(''), isNull);
      expect(webhookUri(null), isNull);
    });
  });
}
