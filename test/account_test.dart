import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:memory_grid/main.dart';
import 'package:memory_grid/systems/account_manager.dart';
import 'package:memory_grid/systems/feedback_api.dart';
import 'package:memory_grid/systems/game_api.dart';
import 'package:memory_grid/systems/online_services.dart';

class FakeGameApi extends Fake implements GameApi {}

class FakeFeedbackApi extends Fake implements FeedbackApi {}

void main() {
  late List<http.Request> requests;
  late Future<http.Response> Function(http.Request) respond;

  String token() {
    String part(Object json) =>
        base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
    final expiry = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;
    return '${part({'alg': 'HS256', 'typ': 'JWT'})}'
        '.${part({'sub': 'u', 'exp': expiry})}.c2ln';
  }

  http.Response json(Object body, [int status = 200]) => http.Response(
        jsonEncode(body),
        status,
        headers: {
          'content-type': 'application/json',
          'x-supabase-api-version': '2024-01-01',
        },
      );

  http.Response session(String username) => json({
        'access_token': token(),
        'token_type': 'bearer',
        'expires_in': 3600,
        'refresh_token': 'refresh',
        'user': {
          'id': 'u',
          'aud': 'authenticated',
          'email': '${username.toLowerCase()}@players.memorygrid.invalid',
          'app_metadata': <String, dynamic>{},
          'user_metadata': {'username': username},
          'created_at': '2026-01-01T00:00:00Z',
        },
      });

  http.Response failure(int status, String code) =>
      json({'code': code, 'message': code}, status);

  AccountManager createManager() {
    final manager = AccountManager(GoTrueClient(
      url: 'http://localhost/auth/v1',
      autoRefreshToken: false,
      flowType: AuthFlowType.implicit,
      httpClient: MockClient((request) {
        requests.add(request);
        return respond(request);
      }),
    ));
    addTearDown(manager.dispose);
    return manager;
  }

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
    requests = [];
    respond = (_) async => session('Player_1');
  });

  group('AccountManager', () {
    test('Usernames follow the database rule', () {
      for (final name in ['abc', 'Player_1', 'a' * 20]) {
        expect(AccountManager.isValidUsername(name), true, reason: name);
      }
      for (final name in ['', 'ab', 'a' * 21, 'ışık', 'a b c', 'a@b.c', 'abc\n']) {
        expect(AccountManager.isValidUsername(name), false, reason: name);
      }
    });

    test('Signing up keeps the typed name but uses a lowercase login', () async {
      final manager = createManager();
      expect(manager.isSignedIn, false);
      expect(await manager.signUp('Player_1', 'test-password'), isNull);

      final body = jsonDecode(requests.single.body) as Map<String, dynamic>;
      expect(requests.single.url.path, endsWith('/signup'));
      expect(body['email'], 'player_1@players.memorygrid.invalid');
      expect(body['data'], {'username': 'Player_1'});
      expect(manager.isSignedIn, true);
      expect(manager.username, 'Player_1');
    });

    test('Server errors are translated', () async {
      final manager = createManager();
      final cases = {
        failure(422, 'user_already_exists'): AccountError.usernameTaken,
        failure(400, 'invalid_credentials'): AccountError.wrongCredentials,
        failure(422, 'weak_password'): AccountError.weakPassword,
        failure(429, 'over_request_rate_limit'): AccountError.tooManyAttempts,
        failure(500, 'unexpected_failure'): AccountError.unknown,
      };
      for (final MapEntry(key: response, value: error) in cases.entries) {
        respond = (_) async => response;
        expect(await manager.signIn('Player_1', 'test-password'), error);
      }
      expect(manager.isSignedIn, false);
    });

    test('Being offline is reported, and signing out still works', () async {
      final manager = createManager();
      await manager.signIn('Player_1', 'test-password');

      respond = (_) async => throw http.ClientException('offline');
      expect(await createManager().signIn('Player_1', 'test-password'),
          AccountError.noConnection);
      await manager.signOut();
      expect(manager.isSignedIn, false);
    });
  });

  group('Account screen', () {
    Future<void> press(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> openScreen(WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 640);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MemoryGridApp(
        online: OnlineServices(
          account: createManager(),
          games: FakeGameApi(),
          feedback: FakeFeedbackApi(),
        ),
      ));
      await press(tester, find.text('GİRİŞ YAP'));
    }

    Future<void> fill(WidgetTester tester, String name, String password) async {
      await tester.enterText(find.byType(TextFormField).first, name);
      await tester.enterText(find.byType(TextFormField).last, password);
    }

    testWidgets('Sign up, see the name in the menu, sign out', (tester) async {
      await openScreen(tester);
      await fill(tester, 'Player_1', 'test-password');
      // Switching between the forms keeps the input
      await press(tester, find.text('Hesabın yok mu? Hesap aç'));
      await press(tester, find.text('HESAP AÇ'));

      expect(requests.single.url.path, endsWith('/signup'));
      expect(find.text('OYNA'), findsOneWidget);
      expect(find.text('Player_1'), findsOneWidget);

      respond = (_) async => http.Response('', 204);
      await press(tester, find.text('Player_1'));
      await press(tester, find.text('ÇIKIŞ YAP'));
      expect(find.text('OYNA'), findsOneWidget);
      expect(find.text('GİRİŞ YAP'), findsOneWidget);
    });

    testWidgets('Invalid input is not sent', (tester) async {
      await openScreen(tester);
      await press(tester, find.text('Hesabın yok mu? Hesap aç'));
      await fill(tester, 'ışık', 'short');
      await press(tester, find.text('HESAP AÇ'));

      expect(find.textContaining('İngilizce harf'), findsOneWidget);
      expect(find.text('En az 8 karakter olmalı'), findsOneWidget);
      expect(requests, isEmpty);
    });

    testWidgets('A failed sign-in shows why and can be retried', (tester) async {
      await openScreen(tester);
      respond = (_) async => failure(400, 'invalid_credentials');
      await fill(tester, 'Player_1', 'wrong');
      await press(tester, find.text('GİRİŞ YAP'));
      expect(find.text('Kullanıcı adı veya şifre yanlış.'), findsOneWidget);

      respond = (_) async => session('Player_1');
      await press(tester, find.text('GİRİŞ YAP'));
      expect(find.text('OYNA'), findsOneWidget);
      expect(find.text('Player_1'), findsOneWidget);
    });

    testWidgets('The game starts without accounts', (tester) async {
      await tester.pumpWidget(const MemoryGridApp());
      expect(find.text('OYNA'), findsOneWidget);
      expect(find.text('GİRİŞ YAP'), findsNothing);
    });
  });
}
