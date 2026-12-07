import 'account_manager.dart';
import 'feedback_api.dart';
import 'game_api.dart';

/// Everything that needs the server. Missing as a whole when Supabase could not
/// start; the game works without it.
class OnlineServices {
  final AccountManager account;
  final GameApi games;
  final FeedbackApi feedback;

  const OnlineServices({
    required this.account,
    required this.games,
    required this.feedback,
  });
}
