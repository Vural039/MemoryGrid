import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ScoreManager {
  static const String _highScoreKey = 'high_score';
  static SharedPreferences? _prefs;
  static final ValueNotifier<int> highScoreNotifier = ValueNotifier<int>(0);

  /// Initialize SharedPreferences. Should be called at app startup.
  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    highScoreNotifier.value = getHighScore();
  }

  /// Get the current saved high score. Returns 0 if not found or not initialized yet.
  static int getHighScore() {
    return _prefs?.getInt(_highScoreKey) ?? 0;
  }

  /// Save the high score to persistent storage if it is higher than the current saved high score.
  static Future<bool> saveHighScore(int score) async {
    if (_prefs == null) return false;
    if (score <= getHighScore()) return false;

    final success = await _prefs!.setInt(_highScoreKey, score);
    if (success) {
      highScoreNotifier.value = score;
    }
    return success;
  }

  /// Reset the high score. Useful for testing.
  static Future<bool> resetHighScore() async {
    if (_prefs == null) return false;
    final success = await _prefs!.remove(_highScoreKey);
    if (success) {
      highScoreNotifier.value = 0;
    }
    return success;
  }
}
