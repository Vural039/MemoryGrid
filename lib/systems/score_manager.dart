import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'game_recorder.dart';

class ScoreManager {
  /// Every rules version has its own high score, like the leaderboard. The
  /// score of version 1 stays stored under 'high_score' but is not shown.
  static const String _highScoreKey =
      'high_score_v${GameRecorder.rulesVersion}';
  static SharedPreferences? _prefs;
  static String? _playerId;
  static final ValueNotifier<int> highScoreNotifier = ValueNotifier<int>(0);

  /// Initialize SharedPreferences. Should be called at app startup.
  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    highScoreNotifier.value = getHighScore();
  }

  static String get _key =>
      _playerId == null ? _highScoreKey : '${_highScoreKey}_$_playerId';

  /// Switch to the high score of an account, or of playing without one (null).
  static void selectPlayer(String? playerId) {
    _playerId = playerId;
    highScoreNotifier.value = getHighScore();
  }

  /// Get the current saved high score. Returns 0 if not found or not initialized yet.
  static int getHighScore() {
    return _prefs?.getInt(_key) ?? 0;
  }

  /// Save the high score to persistent storage if it is higher than the current saved high score.
  static Future<bool> saveHighScore(int score) async {
    if (_prefs == null) return false;
    if (score <= getHighScore()) return false;

    final success = await _prefs!.setInt(_key, score);
    if (success) {
      // Not simply [score]: the player may have changed while saving
      highScoreNotifier.value = getHighScore();
    }
    return success;
  }

  /// Reset the high score. Useful for testing.
  static Future<bool> resetHighScore() async {
    if (_prefs == null) return false;
    final success = await _prefs!.remove(_key);
    if (success) {
      highScoreNotifier.value = 0;
    }
    return success;
  }
}
