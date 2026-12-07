import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:memory_grid/core/leaderboard_entry.dart';
import 'package:memory_grid/main.dart';
import 'package:memory_grid/systems/account_manager.dart';
import 'package:memory_grid/systems/feedback_api.dart';
import 'package:memory_grid/systems/game_api.dart';
import 'package:memory_grid/systems/online_services.dart';

class FakeAccount extends ChangeNotifier implements AccountManager {
  @override
  String? username;

  FakeAccount(this.username);

  @override
  bool get isSignedIn => username != null;

  @override
  String? get userId => username;

  @override
  Future<AccountError?> signIn(String username, String password) async {
    this.username = username;
    notifyListeners();
    return null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeGameApi extends Fake implements GameApi {
  List<LeaderboardEntry> weekly = [];
  List<LeaderboardEntry> allTime = [];
  bool isOffline = false;

  @override
  Future<List<LeaderboardEntry>> fetchLeaderboard({required bool weekly}) async {
    if (isOffline) throw http.ClientException('offline');
    return weekly ? this.weekly : allTime;
  }
}

class FakeFeedbackApi extends Fake implements FeedbackApi {
  final List<String> messages = [];
  FeedbackError? error;

  @override
  Future<FeedbackError?> send(String message) async {
    messages.add(message);
    return error;
  }
}

LeaderboardEntry entry(int place, String name, int score, {bool isMe = false}) =>
    LeaderboardEntry(
        place: place, username: name, score: score, level: 5, isMe: isMe);

void main() {
  late FakeAccount account;
  late FakeGameApi games;
  late FakeFeedbackApi feedback;

  // The default test font is about twice as wide as Roboto
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final flutterRoot = Platform.environment['FLUTTER_ROOT'];
    final bytes = File(
      '$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
    ).readAsBytesSync();
    await (FontLoader('Roboto')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  });

  setUp(() {
    account = FakeAccount('Player_1');
    games = FakeGameApi();
    feedback = FakeFeedbackApi();
  });

  Future<void> press(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  Future<void> openMenu(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MemoryGridApp(
      online: OnlineServices(account: account, games: games, feedback: feedback),
    ));
  }

  group('Leaderboard screen', () {
    testWidgets('Shows both lists and the own place', (tester) async {
      games.weekly = [entry(1, 'Rival', 900)];
      games.allTime = [
        for (int i = 1; i <= 100; i++) entry(i, 'Rival_$i', 100000 - i),
        entry(1234, 'Player_1', 12, isMe: true),
      ];
      await openMenu(tester);
      await press(tester, 'SIRALAMA');
      expect(find.text('Rival'), findsOneWidget);
      expect(find.text('900'), findsOneWidget);
      expect(find.text('Listede henüz skorun yok'), findsOneWidget);

      await press(tester, 'Tüm Zamanlar');
      expect(find.text('Rival_1'), findsOneWidget);
      // Visible without scrolling to the end
      expect(find.text('Senin sıran: 1234  •  12 puan'), findsOneWidget);
    });

    testWidgets('An empty list says so', (tester) async {
      await openMenu(tester);
      await press(tester, 'SIRALAMA');
      expect(find.text('Bu hafta henüz skor yok. İlk sen ol!'), findsOneWidget);
    });

    testWidgets('A failed load can be retried', (tester) async {
      games.isOffline = true;
      games.weekly = [entry(1, 'Rival', 900)];
      await openMenu(tester);
      await press(tester, 'SIRALAMA');
      expect(find.textContaining('yüklenemedi'), findsOneWidget);

      games.isOffline = false;
      await press(tester, 'TEKRAR DENE');
      expect(find.text('Rival'), findsOneWidget);
    });

    testWidgets('Asks to sign in first, then continues', (tester) async {
      account.username = null;
      games.weekly = [entry(1, 'Rival', 900)];
      await openMenu(tester);

      // Going back without signing in returns to the menu
      await press(tester, 'SIRALAMA');
      expect(find.text('Rival'), findsNothing);
      await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
      await tester.pumpAndSettle();
      expect(find.text('OYNA'), findsOneWidget);

      await press(tester, 'SIRALAMA');
      await tester.enterText(find.byType(TextFormField).first, 'Player_1');
      await tester.enterText(find.byType(TextFormField).last, 'test-password');
      await press(tester, 'GİRİŞ YAP');
      expect(find.text('Rival'), findsOneWidget);
    });
  });

  group('Feedback screen', () {
    testWidgets('Sends the trimmed message and returns', (tester) async {
      await openMenu(tester);
      await press(tester, 'Görüş bildir');
      await tester.enterText(find.byType(TextField), '  Güzel oyun \n');
      await press(tester, 'GÖNDER');
      expect(feedback.messages, ['Güzel oyun']);
      expect(find.text('OYNA'), findsOneWidget);
      expect(find.textContaining('teşekkürler'), findsOneWidget);
    });

    testWidgets('Does not send empty or too long messages', (tester) async {
      await openMenu(tester);
      await press(tester, 'Görüş bildir');
      await tester.enterText(find.byType(TextField), '   ');
      await press(tester, 'GÖNDER');
      expect(find.text('Önce mesajını yaz.'), findsOneWidget);

      // 400 visible characters, 2000 for the database
      await tester.enterText(find.byType(TextField), '👨‍👩‍👧' * 400);
      await press(tester, 'GÖNDER');
      expect(find.textContaining('çok uzun'), findsOneWidget);
      expect(feedback.messages, isEmpty);
    });

    testWidgets('Keeps the message when sending fails', (tester) async {
      feedback.error = FeedbackError.limitReached;
      await openMenu(tester);
      await press(tester, 'Görüş bildir');
      await tester.enterText(find.byType(TextField), 'Güzel oyun');
      await press(tester, 'GÖNDER');
      expect(find.textContaining('en fazla 5 mesaj'), findsOneWidget);

      feedback.error = FeedbackError.failed;
      await press(tester, 'GÖNDER');
      expect(find.textContaining('gönderilemedi'), findsOneWidget);
      expect(find.text('Güzel oyun'), findsOneWidget);
    });
  });

  group('Server calls', () {
    late List<http.Request> requests;
    late http.Response response;

    SupabaseClient createClient() {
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
      return client;
    }

    setUp(() {
      requests = [];
      PackageInfo.setMockInitialValues(
        appName: 'MemoryGrid',
        packageName: 'test',
        version: '1.2.3',
        buildNumber: '4',
        buildSignature: '',
      );
    });

    test('Reads the rows of get_leaderboard', () async {
      response = http.Response(
        '[{"place":2,"username":"Player_1","score":598,"level":5,"is_me":true}]',
        200,
      );
      final entries = await GameApi(createClient()).fetchLeaderboard(weekly: true);
      expect(requests.single.url.path, '/rest/v1/rpc/get_leaderboard');
      expect(jsonDecode(requests.single.body),
          {'p_weekly': true, 'p_rules_version': 1});
      expect(entries.single.place, 2);
      expect(entries.single.username, 'Player_1');
      expect(entries.single.score, 598);
      expect(entries.single.isMe, true);
    });

    test('Sends only the feedback columns the database allows', () async {
      response = http.Response('', 201);
      final api = FeedbackApi(createClient());
      expect(await api.send('Hi'), isNull);
      expect(requests.single.url.path, '/rest/v1/feedback');
      expect(jsonDecode(requests.single.body),
          {'message': 'Hi', 'platform': 'android', 'app_version': '1.2.3'});
      // Players may not read feedback, so the new row must not be requested
      expect(requests.single.headers['Prefer'] ?? '',
          isNot(contains('return=representation')));
    });

    test('Recognizes the feedback limit', () async {
      final api = FeedbackApi(createClient());
      response = http.Response(
          '{"code":"P0001","message":"feedback_limit_reached"}', 400);
      expect(await api.send('Hi'), FeedbackError.limitReached);
      response = http.Response('Bad gateway', 502);
      expect(await api.send('Hi'), FeedbackError.failed);
    });
  });
}
