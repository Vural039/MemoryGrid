import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:memory_grid/core/app_info.dart';
import 'package:memory_grid/core/session_record.dart';
import 'package:memory_grid/systems/session_api.dart';
import 'package:memory_grid/systems/session_tracker.dart';

/// Device time; the stopwatch only advances while it is running.
class FakeTime extends Fake implements Stopwatch {
  DateTime now = DateTime(2026, 12, 8, 12);
  Duration _elapsed = Duration.zero;

  @override
  bool isRunning = false;

  @override
  int get elapsedMilliseconds => _elapsed.inMilliseconds;

  @override
  void start() => isRunning = true;

  @override
  void stop() => isRunning = false;

  @override
  void reset() => _elapsed = Duration.zero;

  void pass(Duration time) {
    now = now.add(time);
    if (isRunning) _elapsed += time;
  }
}

/// Keeps the last state of each session, like the database.
class FakeApi extends Fake implements SessionApi {
  final Map<String, SessionRecord> stored = {};
  bool isOffline = false;
  bool accepts = true;

  /// When set, saving waits for it.
  Completer<void>? gate;

  @override
  Future<bool> save(SessionRecord session) async {
    await gate?.future;
    if (isOffline) throw http.ClientException('offline');
    if (accepts) stored[session.id] = session;
    return accepts;
  }
}

void main() {
  const appInfo = AppInfo(platform: 'android', version: '1.2.3');
  late FakeTime time;
  late FakeApi api;
  late SessionTracker tracker;

  Future<SessionTracker> launch() async {
    final tracker =
        SessionTracker(api, appInfo, stopwatch: time, now: () => time.now);
    await tracker.init();
    addTearDown(() => tracker.setPlayer(null)); // stops the timer
    return tracker;
  }

  List<int> storedMinutes() => api.stored.values
      .map((session) => session.durationMs ~/ Duration.millisecondsPerMinute)
      .toList();

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    time = FakeTime();
    api = FakeApi();
    tracker = await launch();
  });

  group('SessionTracker', () {
    test('Records a session from start to hiding the app', () async {
      tracker.setPlayer('a');
      await tracker.sync();
      expect(storedMinutes(), [0]);

      time.pass(const Duration(minutes: 10));
      tracker.handleHide();
      await tracker.sync();
      expect(storedMinutes(), [10]);
      final session = api.stored.values.single;
      expect(session.playerId, 'a');
      expect(session.platform, 'android');
      expect(session.appVersion, '1.2.3');
      expect(session.startedAt, DateTime(2026, 12, 8, 12).toUtc());
      expect(session.lastSeenAt, DateTime(2026, 12, 8, 12, 10).toUtc());
    });

    test('Nothing is recorded without an account', () async {
      time.pass(const Duration(minutes: 10));
      tracker.handleHide();
      tracker.handleShow();
      await tracker.sync();
      expect(tracker.sessions, isEmpty);
      expect(api.stored, isEmpty);
    });

    test('A short absence continues the session', () async {
      tracker.setPlayer('a');
      time.pass(const Duration(minutes: 5));
      tracker.handleHide();
      time.pass(const Duration(minutes: 1));
      tracker.handleShow();
      time.pass(const Duration(minutes: 4));
      tracker.handleHide();
      await tracker.sync();
      expect(storedMinutes(), [10]);
    });

    test('A long absence starts a new session and is not counted', () async {
      tracker.setPlayer('a');
      time.pass(const Duration(minutes: 5));
      tracker.handleHide();
      time.pass(const Duration(hours: 3));
      tracker.handleShow();
      time.pass(const Duration(minutes: 2));
      tracker.handleHide();
      await tracker.sync();
      expect(storedMinutes(), [5, 2]);
    });

    test('Setting the clock back starts a new session', () async {
      tracker.setPlayer('a');
      time.pass(const Duration(minutes: 5));
      tracker.handleHide();
      time.now = time.now.subtract(const Duration(days: 1));
      tracker.handleShow();
      await tracker.sync();
      expect(storedMinutes(), [5, 0]);
    });

    testWidgets('The running session is saved every minute', (tester) async {
      tracker.setPlayer('a');
      for (int i = 0; i < 3; i++) {
        time.pass(SessionTracker.saveInterval);
        await tester.pump(SessionTracker.saveInterval);
      }
      time.pass(const Duration(seconds: 50)); // not saved yet
      expect(tracker.sessions.single.durationMs, 180000);
      tracker.setPlayer(null);
      await tester.pump();
    });

    test('Offline sessions are sent after the next launch', () async {
      api.isOffline = true;
      tracker.setPlayer('a');
      time.pass(const Duration(minutes: 5));
      tracker.handleHide();
      await tracker.sync();
      await tracker.pendingWrites;
      expect(api.stored, isEmpty);

      api.isOffline = false;
      final next = await launch();
      next.setPlayer('a');
      await next.sync();
      expect(storedMinutes(), [5, 0]);
      // Only the running session is still needed on the device
      expect(next.sessions, hasLength(1));
    });

    test('Each account only sends its own sessions', () async {
      api.isOffline = true;
      tracker.setPlayer('a');
      time.pass(const Duration(minutes: 5));
      await tracker.sync();
      api.isOffline = false;

      tracker.setPlayer('b');
      await tracker.sync();
      expect(api.stored.values.map((session) => session.playerId), ['b']);

      tracker.setPlayer('a');
      await tracker.sync();
      expect(storedMinutes(), [0, 5, 0]);
    });

    test('Signing in while hidden starts the session when shown', () async {
      tracker.handleHide();
      tracker.setPlayer('a');
      expect(tracker.sessions, isEmpty);
      tracker.handleShow();
      expect(tracker.sessions, hasLength(1));
    });

    test('A session that grew while being sent is sent again', () async {
      api.gate = Completer();
      tracker.setPlayer('a');
      await pumpEventQueue(); // the first request is now waiting
      time.pass(const Duration(minutes: 5));
      tracker.handleHide();
      api.gate!.complete();
      await tracker.sync();
      expect(storedMinutes(), [5]);
    });

    test('Rejected sessions are dropped', () async {
      api.accepts = false;
      tracker.setPlayer('a');
      await tracker.sync();
      expect(tracker.sessions, isEmpty);
      // The app carries on without the session
      tracker.handleHide();
      tracker.handleShow();
      await tracker.sync();
    });

    test('Corrupt and surplus sessions are dropped', () async {
      SessionRecord old(int i) => SessionRecord(
            id: '$i',
            playerId: 'b',
            startedAt: DateTime.utc(2026),
            utcOffsetMinutes: 180,
            platform: 'android',
            appVersion: '1.0.0',
          );
      SharedPreferences.setMockInitialValues({
        SessionTracker.storageKey: [
          'broken',
          for (int i = 0; i < SessionTracker.maxSessions; i++) old(i).encode(),
        ],
      });
      final next = await launch();
      expect(next.sessions, hasLength(SessionTracker.maxSessions));
      next.setPlayer('a');
      expect(next.sessions, hasLength(SessionTracker.maxSessions));
      expect(next.sessions.first.id, '1');
      expect(next.sessions.last.playerId, 'a');
    });
  });

  group('SessionApi', () {
    late List<http.Request> requests;
    late http.Response response;

    SessionApi createApi() {
      final client = SupabaseClient(
        'http://localhost',
        'key',
        accessToken: () async => 'token',
        httpClient: MockClient((request) async {
          requests.add(request);
          return http.Response(response.body, response.statusCode,
              request: request, headers: {'content-type': 'application/json'});
        }),
      );
      addTearDown(client.dispose);
      return SessionApi(client);
    }

    final session = SessionRecord(
      id: 'id',
      playerId: 'a',
      startedAt: DateTime.utc(2026, 12, 8, 9),
      utcOffsetMinutes: 180,
      platform: 'android',
      appVersion: '1.2.3',
    );

    setUp(() {
      requests = [];
      response = http.Response('', 201);
    });

    test('Creates with the columns the database allows', () async {
      expect(await createApi().save(session), true);
      expect(requests.single.method, 'POST');
      expect(requests.single.url.path, '/rest/v1/sessions');
      expect(requests.single.url.queryParameters['on_conflict'], 'id');
      // Never overwrites: players may not change the other columns
      expect(requests.single.headers['Prefer'],
          contains('resolution=ignore-duplicates'));
      expect(jsonDecode(requests.single.body), {
        'id': 'id',
        'started_at': '2026-12-08T09:00:00.000Z',
        'last_seen_at': '2026-12-08T09:00:00.000Z',
        'utc_offset_minutes': 180,
        'platform': 'android',
        'app_version': '1.2.3',
      });
    });

    test('Updates only last_seen_at of a known session', () async {
      await createApi()
          .save(session.copyWith(sentDurationMs: 0, durationMs: 60000));
      expect(requests.single.method, 'PATCH');
      expect(requests.single.url.queryParameters['id'], 'eq.id');
      expect(jsonDecode(requests.single.body),
          {'last_seen_at': '2026-12-08T09:01:00.000Z'});
    });

    test('Only invalid data is given up', () async {
      final api = createApi();
      response = http.Response('{"code":"23514","message":"check"}', 400);
      expect(await api.save(session), false);
      response = http.Response('{"code":"42501","message":"denied"}', 403);
      await expectLater(api.save(session), throwsA(isA<PostgrestException>()));
    });
  });
}
