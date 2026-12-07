import 'dart:convert';

/// How a game ended.
enum GameEndReason {
  /// All lives were lost.
  died,

  /// The player left through the menu.
  quit,

  /// The app was closed while the game was still running.
  abandoned,
}

/// The stored summary of one game, from level 1 until it ended.
class GameRecord {
  /// Generated on the device, so sending a record twice cannot duplicate it.
  final String id;
  final int score;

  /// Highest level reached.
  final int level;

  /// Start time in UTC.
  final DateTime startedAt;

  /// The player's offset from UTC, to recover the local time of day.
  final int utcOffsetMinutes;

  /// Time spent with the app in the foreground.
  final int durationMs;

  /// Null while the game is still running.
  final GameEndReason? endReason;

  /// Scoring and level rules the game was played under.
  final int rulesVersion;

  /// Account the game belongs to, null if played without one.
  final String? playerId;

  const GameRecord({
    required this.id,
    required this.score,
    required this.level,
    required this.startedAt,
    required this.utcOffsetMinutes,
    required this.durationMs,
    required this.rulesVersion,
    this.endReason,
    this.playerId,
  });

  GameRecord copyWith({
    int? score,
    int? level,
    int? durationMs,
    GameEndReason? endReason,
    String? playerId,
  }) {
    return GameRecord(
      id: id,
      score: score ?? this.score,
      level: level ?? this.level,
      startedAt: startedAt,
      utcOffsetMinutes: utcOffsetMinutes,
      durationMs: durationMs ?? this.durationMs,
      rulesVersion: rulesVersion,
      endReason: endReason ?? this.endReason,
      playerId: playerId ?? this.playerId,
    );
  }

  String encode() => jsonEncode({
        'id': id,
        'score': score,
        'level': level,
        'startedAt': startedAt.toIso8601String(),
        'utcOffsetMinutes': utcOffsetMinutes,
        'durationMs': durationMs,
        'endReason': endReason?.name,
        'rulesVersion': rulesVersion,
        'playerId': playerId,
      });

  /// Returns null if [source] is not a valid record.
  static GameRecord? tryDecode(String source) {
    try {
      final json = jsonDecode(source) as Map<String, dynamic>;
      final endReason = json['endReason'] as String?;
      return GameRecord(
        id: json['id'] as String,
        score: json['score'] as int,
        level: json['level'] as int,
        startedAt: DateTime.parse(json['startedAt'] as String),
        utcOffsetMinutes: json['utcOffsetMinutes'] as int,
        durationMs: json['durationMs'] as int,
        endReason:
            endReason == null ? null : GameEndReason.values.byName(endReason),
        rulesVersion: json['rulesVersion'] as int,
        playerId: json['playerId'] as String?,
      );
    } catch (_) {
      return null;
    }
  }
}
