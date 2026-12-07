import 'package:flutter/material.dart';
import '../systems/game_manager.dart';
import '../systems/online_services.dart';
import '../systems/score_manager.dart';
import '../widgets/glass_card.dart';
import 'account_screen.dart';
import 'feedback_screen.dart';
import 'how_to_play.dart';
import 'leaderboard_screen.dart';

class MainMenuScreen extends StatelessWidget {
  final GameManager gameManager;

  /// Null when the server is unavailable; everything that needs it is hidden.
  final OnlineServices? online;

  const MainMenuScreen({
    super.key,
    required this.gameManager,
    this.online,
  });

  @override
  Widget build(BuildContext context) {
    final online = this.online;

    return Scaffold(
      backgroundColor: const Color(0xFF221E2E), // Retro Charcoal
      body: Stack(
        children: [
          // Decorative background glows
          Positioned(
            top: -100,
            left: -100,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFF9EAA).withValues(alpha: 0.12),
                    blurRadius: 100,
                    spreadRadius: 10,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: -50,
            right: -50,
            child: Container(
              width: 350,
              height: 350,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFC7CEEA).withValues(alpha: 0.12),
                    blurRadius: 120,
                    spreadRadius: 10,
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24.0,
                  vertical: 32.0,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Game Logo/Title
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0xFFFF9EAA).withValues(alpha: 0.3),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFFF9EAA).withValues(alpha: 0.1),
                            blurRadius: 20,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.grid_on_rounded,
                            color: const Color(0xFFFF9EAA),
                            size: 32,
                            shadows: [
                              Shadow(
                                color: const Color(0xFFFF9EAA).withValues(alpha: 0.8),
                                blurRadius: 10,
                              ),
                            ],
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'MemoryGrid',
                            style: TextStyle(
                              fontSize: 36,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.5,
                              color: Colors.white,
                              shadows: [
                                Shadow(
                                  color: const Color(
                                    0xFFFF9EAA,
                                  ).withValues(alpha: 0.5),
                                  blurRadius: 12,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Desenleri ezberle, blokları sıraya al ve yerleştir!',
                      style: TextStyle(
                        color: Colors.white60,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 48),

                    // Action Buttons (Play & How to Play)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 260),
                      child: Column(
                        children: [
                          ElevatedButton(
                            onPressed: () => gameManager.startGame(),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFFF9EAA),
                              foregroundColor: const Color(0xFF221E2E),
                              minimumSize: const Size.fromHeight(56),
                              elevation: 8,
                              shadowColor: const Color(
                                0xFFFF9EAA,
                              ).withValues(alpha: 0.5),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16.0),
                              ),
                            ),
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    'OYNA',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1.5,
                                    ),
                                  ),
                                  SizedBox(width: 8),
                                  Icon(Icons.play_arrow_rounded, size: 22),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          if (online != null) ...[
                            _buildMenuButton(
                              label: 'SIRALAMA',
                              icon: Icons.leaderboard_rounded,
                              onPressed: () => _openSignedIn(
                                context,
                                online,
                                LeaderboardScreen(gameApi: online.games),
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],
                          _buildMenuButton(
                            label: 'NASIL OYNANIR?',
                            icon: Icons.help_outline_rounded,
                            onPressed: () => _open(context, const HowToPlayScreen()),
                          ),
                          if (online != null) ...[
                            const SizedBox(height: 16),
                            ListenableBuilder(
                              listenable: online.account,
                              builder: (context, _) => _buildMenuButton(
                                label: online.account.username ?? 'GİRİŞ YAP',
                                icon: Icons.person_outline_rounded,
                                onPressed: () => _open(
                                  context,
                                  AccountScreen(accountManager: online.account),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          Builder(
                            builder: (context) {
                              final highScore = ScoreManager.getHighScore();

                              return GlassCard(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16.0,
                                  vertical: 12.0,
                                ),
                                borderRadius: BorderRadius.circular(16.0),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 18,
                                      backgroundColor: const Color(
                                        0xFFFF9EAA,
                                      ).withValues(alpha: 0.15),
                                      child: const Icon(
                                        Icons.emoji_events_rounded,
                                        color: Color(0xFFFF9EAA),
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Text(
                                            'En Yüksek Skor',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 0.5,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '$highScore',
                                            style: TextStyle(
                                              color: Colors.white
                                                  .withValues(alpha: 0.7),
                                              fontSize: 11,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                          if (online != null) ...[
                            const SizedBox(height: 8),
                            TextButton.icon(
                              onPressed: () => _openSignedIn(
                                context,
                                online,
                                FeedbackScreen(feedbackApi: online.feedback),
                              ),
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white60,
                              ),
                              icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
                              label: const Text('Görüş bildir'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _open(BuildContext context, Widget screen) {
    return Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (context) => screen),
    );
  }

  /// Open a screen that needs an account, asking the player to sign in first.
  Future<void> _openSignedIn(
    BuildContext context,
    OnlineServices online,
    Widget screen,
  ) async {
    if (!online.account.isSignedIn) {
      await _open(context, AccountScreen(accountManager: online.account));
      if (!context.mounted || !online.account.isSignedIn) return;
    }
    await _open(context, screen);
  }

  Widget _buildMenuButton({
    required String label,
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white70,
        side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
        minimumSize: const Size.fromHeight(56),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.0),
        ),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(width: 8),
            Icon(icon, size: 18),
          ],
        ),
      ),
    );
  }
}
