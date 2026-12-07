import 'dart:math' as math;
import 'score_manager.dart';

class ComboSystem {
  /// Upper limit of the multiplier, so scores cannot grow exponentially.
  static const double maxMultiplier = 5.0;

  int _comboStage = 0;

  int get comboStage => _comboStage;

  /// Combo multiplier: 1.2^comboStage, capped at [maxMultiplier].
  /// Stages:
  /// - Stage 0: 1.2^0 = 1.00
  /// - Stage 1: 1.2^1 = 1.20
  /// - Stage 2: 1.2^2 = 1.44
  /// - Stage 3: 1.2^3 = 1.728
  /// - Stage 4: 1.2^4 = 2.0736
  /// - Stage 9 and above: 5.00 (1.2^9 = 5.16 exceeds the cap)
  double get multiplier =>
      math.min(math.pow(1.2, _comboStage).toDouble(), maxMultiplier);

  void increment() {
    _comboStage++;
  }

  void breakCombo() {
    _comboStage = 0;
  }

  void reset() {
    _comboStage = 0;
  }
}

class PointsSystem {
  static const int basePointsPerTile = 10;

  int _score = 0;
  int _bestScore = 0;

  PointsSystem() {
    _bestScore = ScoreManager.getHighScore();
  }

  int get score => _score;
  int get bestScore => _bestScore;

  /// Add points for a correct placement, returning the points added.
  int addCorrectPlacement(double comboMultiplier) {
    final pointsToAdd = (basePointsPerTile * comboMultiplier).round();
    _score += pointsToAdd;
    if (_score > _bestScore) {
      _bestScore = _score;
      ScoreManager.saveHighScore(_bestScore);
    }
    return pointsToAdd;
  }

  /// Reset the current score (for when starting a new game).
  void resetScore() {
    _score = 0;
  }

  /// Override best score (e.g. if we want to seed or load it).
  void setBestScore(int value) {
    if (value > _bestScore) {
      _bestScore = value;
      ScoreManager.saveHighScore(_bestScore);
    }
  }

  /// Sync the internal best score with an external value (e.g., from DB sync on login).
  void syncBestScore(int value) {
    _bestScore = value;
  }
}

