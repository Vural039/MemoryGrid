import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/supabase_config.dart';
import 'systems/account_manager.dart';
import 'systems/game_api.dart';
import 'systems/game_manager.dart';
import 'systems/game_recorder.dart';
import 'systems/game_sync.dart';
import 'systems/score_manager.dart';
import 'screens/main_menu.dart';
import 'screens/game_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ScoreManager.init();
  final recorder = GameRecorder();
  await recorder.init();

  final accountManager = await _connectAccount();
  if (accountManager != null) _startSync(recorder, accountManager);

  runApp(MemoryGridApp(recorder: recorder, accountManager: accountManager));
}

/// Returns null if Supabase cannot start: the game must work without it.
Future<AccountManager?> _connectAccount() async {
  try {
    await Supabase.initialize(
      url: SupabaseConfig.url,
      publishableKey: SupabaseConfig.publishableKey,
      // Accounts use a password only, so no link ever carries a session
      authOptions: const FlutterAuthClientOptions(detectSessionInUri: false),
    );
    return AccountManager(Supabase.instance.client.auth);
  } catch (error) {
    debugPrint('Supabase could not start: $error');
    return null;
  }
}

/// Keep games and high score connected to whoever is signed in.
void _startSync(GameRecorder recorder, AccountManager accountManager) {
  final sync = GameSync(recorder, GameApi(Supabase.instance.client));
  void updatePlayer() => sync.setPlayer(accountManager.userId);
  accountManager.addListener(updatePlayer);
  updatePlayer();
  AppLifecycleListener(onResume: sync.sync);
}

class MemoryGridApp extends StatelessWidget {
  final Widget? homeOverride;
  final GameRecorder? recorder;
  final AccountManager? accountManager;

  const MemoryGridApp({
    super.key,
    this.homeOverride,
    this.recorder,
    this.accountManager,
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
          GameContainer(recorder: recorder, accountManager: accountManager),
    );
  }
}

class GameContainer extends StatefulWidget {
  final GameRecorder? recorder;
  final AccountManager? accountManager;

  const GameContainer({super.key, this.recorder, this.accountManager});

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
            accountManager: widget.accountManager,
          );
        } else {
          return GameScreen(gameManager: _gameManager);
        }
      },
    );
  }
}
