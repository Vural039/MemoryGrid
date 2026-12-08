import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../core/app_info.dart';
import '../core/session_record.dart';
import 'session_api.dart';
import 'sync_loop.dart';

/// Records when signed-in players use the app and for how long.
///
/// Sessions are saved on the device first and stay there until the server has
/// them. Sending is tried when a session starts, when the app is hidden and
/// when it is shown again.
class SessionTracker {
  /// Coming back within this time continues the session.
  static const Duration maxAway = Duration(minutes: 1);

  /// At most this much is lost if the app is closed without notice.
  static const Duration saveInterval = Duration(minutes: 1);

  /// The oldest sessions are dropped beyond this limit.
  static const int maxSessions = 200;

  static const String storageKey = 'sessions';

  final SessionApi _api;
  final AppInfo _appInfo;
  final Stopwatch _stopwatch;
  final DateTime Function() _now;
  late final SyncLoop _syncLoop = SyncLoop(_sendSessions);

  /// The running session and all sessions the server does not fully know.
  final List<SessionRecord> _sessions = [];

  SharedPreferences? _prefs;
  Future<void> _pendingWrites = Future.value();
  String? _playerId;
  String? _currentId;
  bool _isVisible = true;
  DateTime? _hiddenAt;
  Duration _away = Duration.zero;
  Timer? _saveTimer;

  SessionTracker(
    this._api,
    this._appInfo, {
    Stopwatch? stopwatch,
    DateTime Function()? now,
  })  : _stopwatch = stopwatch ?? Stopwatch(),
        _now = now ?? DateTime.now;

  List<SessionRecord> get sessions => List.unmodifiable(_sessions);

  /// Completes when everything recorded so far has been written.
  Future<void> get pendingWrites => _pendingWrites;

  /// Load sessions waiting from earlier launches. Call once, before [setPlayer].
  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _prefs = prefs;
    final stored = prefs.get(storageKey);
    if (stored is List) {
      _sessions.addAll(
        stored.whereType<String>().map(SessionRecord.tryDecode).nonNulls,
      );
    }
  }

  /// Switch to the account with this ID. Nothing is recorded without one (null).
  void setPlayer(String? playerId) {
    if (playerId == _playerId) return;
    _end();
    _playerId = playerId;
    _start();
    sync();
  }

  /// The app is no longer visible.
  void handleHide() {
    if (!_isVisible) return;
    _isVisible = false;
    _hiddenAt = _now();
    _saveTimer?.cancel();
    _stopwatch.stop();
    _updateDuration();
    sync();
  }

  /// The app is visible again.
  void handleShow() {
    if (_isVisible) return;
    _isVisible = true;

    // Clock time, because a stopwatch may stand still while the phone sleeps
    final away = _now().difference(_hiddenAt!);
    if (_currentId != null && !away.isNegative && away <= maxAway) {
      _away += away;
      _run();
    } else {
      _end();
      _start();
    }
    sync();
  }

  /// Send everything the server does not know yet.
  Future<void> sync() => _syncLoop.run();

  void _start() {
    final playerId = _playerId;
    if (playerId == null || !_isVisible) return;

    final now = _now();
    final session = SessionRecord(
      id: const Uuid().v4(),
      playerId: playerId,
      startedAt: now.toUtc(),
      utcOffsetMinutes: now.timeZoneOffset.inMinutes,
      platform: _appInfo.platform,
      appVersion: _appInfo.version,
    );
    _currentId = session.id;
    _sessions.add(session);
    if (_sessions.length > maxSessions) {
      _sessions.removeRange(0, _sessions.length - maxSessions);
    }
    _away = Duration.zero;
    _stopwatch.reset();
    _run();
    _save();
  }

  void _run() {
    _stopwatch.start();
    _saveTimer?.cancel();
    _saveTimer = Timer.periodic(saveInterval, (_) => _updateDuration());
  }

  void _end() {
    if (_currentId == null) return;
    _saveTimer?.cancel();
    _stopwatch.stop();
    _updateDuration();
    _currentId = null;
    _removeSent();
  }

  void _updateDuration() {
    final index = _sessions.indexWhere((session) => session.id == _currentId);
    if (index == -1) return;
    _sessions[index] = _sessions[index].copyWith(
      durationMs: _away.inMilliseconds + _stopwatch.elapsedMilliseconds,
    );
    _save();
  }

  void _removeSent() {
    _sessions.removeWhere(
      (session) => session.id != _currentId && session.isSent,
    );
    _save();
  }

  Future<void> _sendSessions() async {
    final playerId = _playerId;
    final waiting = _sessions
        .where((session) => session.playerId == playerId && !session.isSent)
        .toList();
    for (final session in waiting) {
      // The server stores sessions under whoever is signed in right now
      if (_playerId != playerId) return;
      final isAccepted = await _api.save(session);

      final index = _sessions.indexWhere((other) => other.id == session.id);
      if (index == -1) continue;
      if (isAccepted) {
        // The session may have become longer while it was being sent
        _sessions[index] =
            _sessions[index].copyWith(sentDurationMs: session.durationMs);
      } else {
        debugPrint('Session rejected by the server: ${session.encode()}');
        _sessions.removeAt(index);
      }
      _removeSent();
    }
  }

  /// Run writes one after another. A failed write must not stop the game.
  void _save() {
    final prefs = _prefs;
    if (prefs == null) return;
    final encoded = _sessions.map((session) => session.encode()).toList();
    _pendingWrites = _pendingWrites.then((_) async {
      try {
        await prefs.setStringList(storageKey, encoded);
      } catch (error) {
        debugPrint('Saving the sessions failed: $error');
      }
    });
  }
}
