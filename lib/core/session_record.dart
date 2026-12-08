import 'dart:convert';

/// One period in which a signed-in player used the app.
class SessionRecord {
  /// Generated on the device, so sending a session twice cannot duplicate it.
  final String id;
  final String playerId;

  /// Start time in UTC.
  final DateTime startedAt;

  /// The player's offset from UTC, to recover the local time of day.
  final int utcOffsetMinutes;

  final String platform;
  final String appVersion;

  /// Time from the start until the app was last seen in use.
  final int durationMs;

  /// The duration the server knows, null if it does not know the session yet.
  final int? sentDurationMs;

  const SessionRecord({
    required this.id,
    required this.playerId,
    required this.startedAt,
    required this.utcOffsetMinutes,
    required this.platform,
    required this.appVersion,
    this.durationMs = 0,
    this.sentDurationMs,
  });

  DateTime get lastSeenAt => startedAt.add(Duration(milliseconds: durationMs));

  bool get isSent => sentDurationMs == durationMs;

  SessionRecord copyWith({int? durationMs, int? sentDurationMs}) {
    return SessionRecord(
      id: id,
      playerId: playerId,
      startedAt: startedAt,
      utcOffsetMinutes: utcOffsetMinutes,
      platform: platform,
      appVersion: appVersion,
      durationMs: durationMs ?? this.durationMs,
      sentDurationMs: sentDurationMs ?? this.sentDurationMs,
    );
  }

  String encode() => jsonEncode({
        'id': id,
        'playerId': playerId,
        'startedAt': startedAt.toIso8601String(),
        'utcOffsetMinutes': utcOffsetMinutes,
        'platform': platform,
        'appVersion': appVersion,
        'durationMs': durationMs,
        'sentDurationMs': sentDurationMs,
      });

  /// Returns null if [source] is not a valid record.
  static SessionRecord? tryDecode(String source) {
    try {
      final json = jsonDecode(source) as Map<String, dynamic>;
      return SessionRecord(
        id: json['id'] as String,
        playerId: json['playerId'] as String,
        startedAt: DateTime.parse(json['startedAt'] as String),
        utcOffsetMinutes: json['utcOffsetMinutes'] as int,
        platform: json['platform'] as String,
        appVersion: json['appVersion'] as String,
        durationMs: json['durationMs'] as int,
        sentDurationMs: json['sentDurationMs'] as int?,
      );
    } catch (_) {
      return null;
    }
  }
}
