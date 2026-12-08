import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/app_info.dart';
import 'core/supabase_config.dart';
import 'systems/account_manager.dart';
import 'systems/feedback_api.dart';
import 'systems/game_api.dart';
import 'systems/game_manager.dart';
import 'systems/game_recorder.dart';
import 'systems/game_sync.dart';
import 'systems/online_services.dart';
import 'systems/score_manager.dart';
import 'systems/session_api.dart';
import 'systems/session_tracker.dart';
import 'screens/main_menu.dart';
import 'screens/game_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ScoreManager.init();
  final recorder = GameRecorder();
  await recorder.init();

  final online = await _connect();
  if (online != null) {
    _startSync(recorder, online);
    await _startSessions(online);
  }

  runApp(MemoryGridApp(recorder: recorder, online: online));
}

/// Returns null if Supabase cannot start: the game must work without it.
Future<OnlineServices?> _connect() async {
  try {
    await Supabase.initialize(
      url: SupabaseConfig.url,
      publishableKey: SupabaseConfig.publishableKey,
      // Accounts use a password only, so no link ever carries a session
      authOptions: const FlutterAuthClientOptions(detectSessionInUri: false),
    );
    final client = Supabase.instance.client;
    return OnlineServices(
      account: AccountManager(client.auth),
      games: GameApi(client),
      feedback: FeedbackApi(client),
    );
  } catch (error) {
    debugPrint('Supabase could not start: $error');
    return null;
  }
}

/// Keep games and high score connected to whoever is signed in.
void _startSync(GameRecorder recorder, OnlineServices online) {
  final sync = GameSync(recorder, online.games);
  void updatePlayer() => sync.setPlayer(online.account.userId);
  online.account.addListener(updatePlayer);
  updatePlayer();
  AppLifecycleListener(onResume: sync.sync);
}

/// Record when the signed-in player uses the app. The game must start even if
/// this fails.
Future<void> _startSessions(OnlineServices online) async {
  try {
    final tracker = SessionTracker(
      SessionApi(Supabase.instance.client),
      await AppInfo.load(),
    );
    await tracker.init();
    void updatePlayer() => tracker.setPlayer(online.account.userId);
    online.account.addListener(updatePlayer);
    updatePlayer();
    AppLifecycleListener(
      onHide: tracker.handleHide,
      onShow: tracker.handleShow,
    );
  } catch (error) {
    debugPrint('Sessions are not recorded: $error');
  }
}

class MemoryGridApp extends StatelessWidget {
  final Widget? homeOverride;
  final GameRecorder? recorder;
  final OnlineServices? online;

  const MemoryGridApp({
    super.key,
    this.homeOverride,
    this.recorder,
    this.online,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MemoryGrid',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF221E2E),
        primaryColor: const Color(0xFFFF9EAA),
        useMaterial3: true,
      ),
      home: homeOverride ??
          GameContainer(recorder: recorder, online: online),
    );
  }
}

class GameContainer extends StatefulWidget {
  final GameRecorder? recorder;
  final OnlineServices? online;

  const GameContainer({super.key, this.recorder, this.online});

  @override
  State<GameContainer> createState() => _GameContainerState();
}

class _GameContainerState extends State<GameContainer> with WidgetsBindingObserver {
  late final GameManager _gameManager;

  @override
  void initState() {
    super.initState();
    _gameManager = GameManager(recorder: widget.recorder);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _gameManager.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      _gameManager.handleFocusLoss();
    } else if (state == AppLifecycleState.resumed) {
      _gameManager.handleFocusGain();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _gameManager,
      builder: (context, _) {
        if (_gameManager.phase == GamePhase.mainMenu) {
          return MainMenuScreen(
            gameManager: _gameManager,
            online: widget.online,
          );
        } else {
          return GameScreen(gameManager: _gameManager);
        }
      },
    );
  }
}
