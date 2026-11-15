import 'package:flutter/material.dart';
import 'systems/game_manager.dart';
import 'systems/score_manager.dart';
import 'screens/main_menu.dart';
import 'screens/game_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ScoreManager.init();

  runApp(const MemoryGridApp());
}

class MemoryGridApp extends StatelessWidget {
  final Widget? homeOverride;

  const MemoryGridApp({super.key, this.homeOverride});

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
      home: homeOverride ?? const GameContainer(),
    );
  }
}

class GameContainer extends StatefulWidget {
  const GameContainer({super.key});

  @override
  State<GameContainer> createState() => _GameContainerState();
}

class _GameContainerState extends State<GameContainer> with WidgetsBindingObserver {
  late final GameManager _gameManager;

  @override
  void initState() {
    super.initState();
    _gameManager = GameManager();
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
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _gameManager,
      builder: (context, _) {
        if (_gameManager.phase == GamePhase.mainMenu) {
          return MainMenuScreen(gameManager: _gameManager);
        } else {
          return GameScreen(gameManager: _gameManager);
        }
      },
    );
  }
}
