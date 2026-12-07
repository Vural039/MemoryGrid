import 'package:flutter/foundation.dart';

import '../core/game_record.dart';
import 'game_api.dart';
import 'game_recorder.dart';
import 'score_manager.dart';

/// Connects the games and the high score on this device to the player's account.
///
/// Games wait on the device until the server has them. A failed attempt is
/// repeated by the next [sync]: at launch, on sign-in, after each game and when
/// the app returns to the foreground.
class GameSync {
  // Removing games rewrites the whole list, so do it in batches. Sending a game
  // again after a crash is harmless.
  static const int _batchSize = 20;

  final GameRecorder _recorder;
  final GameApi _api;

  String? _playerId;
  bool _hasServerBest = false;
  Future<void>? _running;
  bool _runAgain = false;

  GameSync(this._recorder, this._api) {
    _recorder.onGameFinished = sync;
  }

  /// Switch to the account with this ID, or to playing without one (null).
  /// Games played without an account go to the first account that signs in.
  void setPlayer(String? playerId) {
    if (playerId == _playerId) return;
    _playerId = playerId;
    _hasServerBest = false;
    _recorder.playerId = playerId;
    ScoreManager.selectPlayer(playerId);
    if (playerId == null) return;

    _recorder.claimGames(playerId);
    for (final game in _gamesOf(playerId)) {
      if (game.rulesVersion == GameRecorder.rulesVersion) {
        ScoreManager.saveHighScore(game.score);
      }
    }
    sync();
  }

  /// Send waiting games and load the best score of the account.
  Future<void> sync() {
    if (_running != null) {
      _runAgain = true;
      return _running!;
    }
    return _running = _run();
  }

  Future<void> _run() async {
    // Let sync() store the future before this can finish
    await null;
    do {
      _runAgain = false;
      final playerId = _playerId;
      if (playerId == null) continue;
      try {
        await _sendGames(playerId);
        await _loadBest(playerId);
      } catch (error) {
        debugPrint('Sync stopped, will be retried: $error');
      }
    } while (_runAgain);
    // Directly after the last check, so no request in between gets lost
    _running = null;
  }

  Future<void> _sendGames(String playerId) async {
    final done = <String>{};
    try {
      for (final game in _gamesOf(playerId)) {
        // The server stores games under whoever is signed in right now
        if (_playerId != playerId) return;
        final result = await _api.submit(game);
        if (result == SubmitResult.unsupported) continue;
        if (result == SubmitResult.rejected) {
          debugPrint('Game rejected by the server: ${game.encode()}');
        }
        done.add(game.id);
        if (done.length >= _batchSize) {
          _recorder.removeGames(done);
          done.clear();
        }
      }
    } finally {
      _recorder.removeGames(done);
    }
  }

  Future<void> _loadBest(String playerId) async {
    if (_hasServerBest || _playerId != playerId) return;
    final best = await _api.fetchBestScore();
    if (_playerId != playerId) return;
    _hasServerBest = true;
    if (best != null) await ScoreManager.saveHighScore(best);
  }

  List<GameRecord> _gamesOf(String playerId) => _recorder.finishedGames
      .where((game) => game.playerId == playerId)
      .toList();
}
