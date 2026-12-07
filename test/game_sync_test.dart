import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:memory_grid/core/game_record.dart';
import 'package:memory_grid/systems/game_api.dart';
import 'package:memory_grid/systems/game_manager.dart';
import 'package:memory_grid/systems/game_recorder.dart';
import 'package:memory_grid/systems/game_sync.dart';
import 'package:memory_grid/systems/score_manager.dart';

class FakeApi extends Fake implements GameApi {
  final List<GameRecord> sent = [];
  bool isOffline = false;
  int? best;
  SubmitResult Function(GameRecord game) answer = (_) => SubmitResult.stored;

  /// When set, submitting waits for it.
  Completer<void>? gate;

  @override
  Future<SubmitResult> submit(GameRecord game) async {
    await gate?.future;
    if (isOffline) throw http.ClientException('offline');
    sent.add(game);
    return answer(game);
  }

  @override
  Future<int?> fetchBestScore() async {
    if (isOffline) throw http.ClientException('offline');
    return best;
  }
}

void main() {
  late GameRecorder recorder;
  late FakeApi api;
  late GameSync sync;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await ScoreManager.init();
    ScoreManager.selectPlayer(null);
    recorder = GameRecorder();
    await recorder.init();
    api = FakeApi();
    sync = GameSync(recorder, api);
  });

  void play(int score) {
    recorder.start();
    recorder.update(score: score, level: 1);
    ScoreManager.saveHighScore(score);
    recorder.finish(GameEndReason.died);
  }

  List<int> sentScores() => api.sent.map((game) => game.score).toList();

  group('GameSync', () {
    test('Games played without an account go to the first one signing in',
        () async {
      play(12);
      play(26);
      await sync.sync();
      expect(api.sent, isEmpty);

      api.isOffline = true;
      sync.setPlayer('a');
      await sync.sync();
      expect(ScoreManager.getHighScore(), 26);

      // The games stay with the first account even though they were not sent
      api.isOffline = false;
      sync.setPlayer('b');
      await sync.sync();
      expect(api.sent, isEmpty);
      expect(ScoreManager.getHighScore(), 0);

      sync.setPlayer('a');
      await sync.sync();
      expect(sentScores(), [12, 26]);
      expect(recorder.finishedGames, isEmpty);
    });

    test('A finished game is sent right away', () async {
      sync.setPlayer('a');
      await sync.sync();
      play(12);
      await sync.sync();
      expect(sentScores(), [12]);
      expect(recorder.finishedGames, isEmpty);
    });

    test('Offline games are kept across launches and sent later', () async {
      sync.setPlayer('a');
      api.isOffline = true;
      play(12);
      await sync.sync();
      await recorder.pendingWrites;

      final nextRecorder = GameRecorder();
      await nextRecorder.init();
      final nextApi = FakeApi();
      final nextSync = GameSync(nextRecorder, nextApi)..setPlayer('a');
      await nextSync.sync();
      expect(nextApi.sent.single.score, 12);
      expect(nextRecorder.finishedGames, isEmpty);
    });

    test('Removing sent games keeps the running game', () async {
      sync.setPlayer('a');
      api.gate = Completer();
      play(12);
      recorder.start();
      recorder.update(score: 26, level: 2);
      api.gate!.complete();
      await sync.sync();
      await recorder.pendingWrites;
      expect(recorder.finishedGames, isEmpty);

      // Closing the app now must still record the running game
      final next = GameRecorder();
      await next.init();
      expect(next.finishedGames.single.score, 26);
      expect(next.finishedGames.single.playerId, 'a');
      expect(next.finishedGames.single.endReason, GameEndReason.abandoned);
    });

    test('Switching accounts while sending does not mix up games', () async {
      sync.setPlayer('a');
      await sync.sync();
      api.gate = Completer();
      play(12);
      play(26);
      await pumpEventQueue(); // the first request is now waiting
      sync.setPlayer('b');
      api.gate!.complete();
      await sync.sync();

      // The request already on its way finishes, the next one is not started
      expect(sentScores(), [12]);
      expect(recorder.finishedGames.single.playerId, 'a');
    });

    test('Invalid games are dropped, games with unknown rules are kept',
        () async {
      api.answer = (game) => switch (game.score) {
            1 => SubmitResult.rejected,
            2 => SubmitResult.unsupported,
            _ => SubmitResult.stored,
          };
      play(1);
      play(2);
      play(3);
      sync.setPlayer('a');
      await sync.sync();
      expect(recorder.finishedGames.map((game) => game.score), [2]);
    });

    test('A long queue is sent completely', () async {
      for (int i = 0; i < 45; i++) {
        play(i);
      }
      sync.setPlayer('a');
      await sync.sync();
      expect(api.sent, hasLength(45));
      expect(recorder.finishedGames, isEmpty);
    });

    test('The high score belongs to the account', () async {
      final manager = GameManager(recorder: recorder);
      play(50);
      api.best = 300;
      sync.setPlayer('a');
      await sync.sync();
      expect(manager.pointsSystem.bestScore, 300);

      api.best = null;
      sync.setPlayer('b');
      await sync.sync();
      expect(manager.pointsSystem.bestScore, 0);

      // Still known offline
      api.isOffline = true;
      sync.setPlayer('a');
      await sync.sync();
      expect(manager.pointsSystem.bestScore, 300);

      sync.setPlayer(null);
      expect(manager.pointsSystem.bestScore, 50);
      manager.dispose();
    });

    test('A lower score on the server does not replace the local one', () async {
      api.best = 20;
      play(50);
      sync.setPlayer('a');
      await sync.sync();
      expect(ScoreManager.getHighScore(), 50);
    });
  });

  test('Records saved before accounts existed can still be read', () {
    final old = GameRecord.tryDecode(
      '{"id":"x","score":12,"level":1,"startedAt":"2026-12-07T12:00:00.000Z",'
      '"utcOffsetMinutes":180,"durationMs":5,"endReason":"died","rulesVersion":1}',
    );
    expect(old, isNotNull);
    expect(old!.playerId, isNull);
  });

  group('GameApi', () {
    late List<http.Request> requests;
    late http.Response response;

    GameApi createApi() {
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
      return GameApi(client);
    }

    http.Response failure(int status, String code, String message) =>
        http.Response(
            jsonEncode({'code': code, 'message': message, 'details': null, 'hint': null}),
            status);

    final game = GameRecord(
      id: 'id',
      score: 598,
      level: 5,
      startedAt: DateTime.utc(2026, 12, 7, 12),
      utcOffsetMinutes: 180,
      durationMs: 120000,
      endReason: GameEndReason.died,
      rulesVersion: 1,
      playerId: 'a',
    );

    setUp(() => requests = []);

    test('Submits the parameters of submit_game', () async {
      response = http.Response('', 204);
      expect(await createApi().submit(game), SubmitResult.stored);
      expect(requests.single.url.path, '/rest/v1/rpc/submit_game');
      expect(requests.single.headers['Authorization'], 'Bearer token');
      expect(jsonDecode(requests.single.body), {
        'p_id': 'id',
        'p_score': 598,
        'p_level': 5,
        'p_started_at': '2026-12-07T12:00:00.000Z',
        'p_utc_offset_minutes': 180,
        'p_duration_ms': 120000,
        'p_end_reason': 'died',
        'p_rules_version': 1,
      });
    });

    test('Only permanent errors give up on a game', () async {
      final api = createApi();
      response = failure(400, '23514', 'violates check constraint');
      expect(await api.submit(game), SubmitResult.rejected);
      response = failure(400, '22P02', 'invalid input syntax');
      expect(await api.submit(game), SubmitResult.rejected);
      response = failure(400, 'P0001', 'unknown_rules_version');
      expect(await api.submit(game), SubmitResult.unsupported);

      for (final temporary in [
        failure(400, 'P0001', 'game_limit_reached'),
        failure(401, '42501', 'permission denied'),
        failure(404, 'PGRST202', 'function not found'),
        http.Response('Bad gateway', 502),
      ]) {
        response = temporary;
        await expectLater(
            api.submit(game), throwsA(isA<PostgrestException>()));
      }
    });

    test('Loads the best valid score', () async {
      final api = createApi();
      response = http.Response('[{"score": 598}]', 200);
      expect(await api.fetchBestScore(), 598);
      final query = requests.single.url.queryParameters;
      expect(query['is_suspicious'], 'eq.false');
      expect(query['rules_version'], 'eq.1');
      expect(query['order'], startsWith('score.desc'));

      response = http.Response('[]', 200);
      expect(await api.fetchBestScore(), isNull);
    });
  });
}
