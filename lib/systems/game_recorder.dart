import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../core/game_record.dart';

/// Records every game on the device.
///
/// The running game is saved after each change, so it survives the app being
/// closed. Without [init] nothing is written to storage.
class GameRecorder {
  /// Increase whenever scoring or level rules change: scores made under
  /// different rules cannot be compared.
  static const int rulesVersion = 1;

  /// The oldest records are dropped beyond this limit.
  static const int maxFinishedGames = 500;

  static const String activeGameKey = 'active_game';
  static const String finishedGamesKey = 'finished_games';

  // A stopwatch instead of clock times: changing the device clock must not
  // change the duration.
  final Stopwatch _stopwatch;
  final List<GameRecord> _finishedGames = [];

  SharedPreferences? _prefs;
  GameRecord? _activeGame;
  Future<void> _pendingWrites = Future.value();

  /// Account that new games belong to, null when signed out.
  String? playerId;

  /// Called after a game has ended.
  VoidCallback? onGameFinished;

  GameRecorder({Stopwatch? stopwatch}) : _stopwatch = stopwatch ?? Stopwatch();

  GameRecord? get activeGame => _activeGame;

  /// Finished games, oldest first.
  List<GameRecord> get finishedGames => List.unmodifiable(_finishedGames);

  /// Completes when everything recorded so far has been written.
  Future<void> get pendingWrites => _pendingWrites;

  /// Load stored games and close a game left running by the previous launch.
  /// Should be called once at app startup, before a game starts.
  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _prefs = prefs;

    final stored = prefs.get(finishedGamesKey);
    if (stored is List) {
      _finishedGames.addAll(
        stored.whereType<String>().map(GameRecord.tryDecode).nonNulls,
      );
    }

    final unfinished = prefs.get(activeGameKey);
    if (unfinished == null) return;
    final game = unfinished is String ? GameRecord.tryDecode(unfinished) : null;
    if (game != null) {
      _addFinished(game.copyWith(endReason: GameEndReason.abandoned));
    }
    _saveFinished();
    await _pendingWrites;
  }

  /// Start recording a new game. A game still running counts as quit.
  void start() {
    finish(GameEndReason.quit);

    final now = DateTime.now();
    _stopwatch
      ..reset()
      ..start();
    _activeGame = GameRecord(
      id: const Uuid().v4(),
      score: 0,
      level: 1,
      startedAt: now.toUtc(),
      utcOffsetMinutes: now.timeZoneOffset.inMinutes,
      durationMs: 0,
      rulesVersion: rulesVersion,
      playerId: playerId,
    );
    _saveActive();
  }

  /// Save the progress of the running game.
  void update({required int score, required int level}) {
    final game = _activeGame;
    if (game == null) return;
    _activeGame = game.copyWith(
      score: score,
      level: level,
      durationMs: _stopwatch.elapsedMilliseconds,
    );
    _saveActive();
  }

  /// Stop counting time while the app is in the background.
  void pause() {
    final game = _activeGame;
    if (game == null || !_stopwatch.isRunning) return;
    _stopwatch.stop();
    _activeGame = game.copyWith(durationMs: _stopwatch.elapsedMilliseconds);
    _saveActive();
  }

  /// Continue counting time after [pause].
  void resume() {
    if (_activeGame != null) _stopwatch.start();
  }

  /// Close the running game. Does nothing if it has already ended.
  void finish(GameEndReason reason) {
    final game = _activeGame;
    if (game == null) return;
    _stopwatch.stop();
    _activeGame = null;
    _addFinished(game.copyWith(
      durationMs: _stopwatch.elapsedMilliseconds,
      endReason: reason,
    ));
    _saveFinished();
    onGameFinished?.call();
  }

  /// Assign all finished games without an account to [playerId].
  void claimGames(String playerId) {
    if (_finishedGames.every((game) => game.playerId != null)) return;
    for (int i = 0; i < _finishedGames.length; i++) {
      if (_finishedGames[i].playerId == null) {
        _finishedGames[i] = _finishedGames[i].copyWith(playerId: playerId);
      }
    }
    _saveFinishedList();
  }

  /// Forget finished games that no longer need to be kept.
  void removeGames(Set<String> ids) {
    if (ids.isEmpty) return;
    _finishedGames.removeWhere((game) => ids.contains(game.id));
    _saveFinishedList();
  }

  void _addFinished(GameRecord game) {
    // Already stored if the app closed between the two writes of _saveFinished
    if (_finishedGames.any((finished) => finished.id == game.id)) return;
    _finishedGames.add(game);
    if (_finishedGames.length > maxFinishedGames) {
      _finishedGames.removeRange(0, _finishedGames.length - maxFinishedGames);
    }
  }

  void _saveActive() {
    final encoded = _activeGame!.encode();
    _write((prefs) => prefs.setString(activeGameKey, encoded));
  }

  /// Store the finished games first and clear the running game only after that
  /// succeeded, so a crash in between cannot lose the game.
  void _saveFinished() {
    final encoded = _finishedGames.map((game) => game.encode()).toList();
    _write((prefs) async {
      if (await prefs.setStringList(finishedGamesKey, encoded)) {
        await prefs.remove(activeGameKey);
      }
    });
  }

  /// Store the finished games without touching the running game.
  void _saveFinishedList() {
    final encoded = _finishedGames.map((game) => game.encode()).toList();
    _write((prefs) => prefs.setStringList(finishedGamesKey, encoded));
  }

  /// Run writes one after another. A failed write must not stop the game.
  void _write(Future<void> Function(SharedPreferences prefs) action) {
    final prefs = _prefs;
    if (prefs == null) return;
    _pendingWrites = _pendingWrites.then((_) async {
      try {
        await action(prefs);
      } catch (error) {
        debugPrint('Saving the game record failed: $error');
      }
    });
  }
}
