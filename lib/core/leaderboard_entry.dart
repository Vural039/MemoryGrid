/// One row of the leaderboard: a player's best game.
class LeaderboardEntry {
  /// Players with the same score share a place.
  final int place;
  final String username;
  final int score;
  final int level;

  /// Whether this is the signed-in player.
  final bool isMe;

  const LeaderboardEntry({
    required this.place,
    required this.username,
    required this.score,
    required this.level,
    required this.isMe,
  });

  factory LeaderboardEntry.fromJson(Map<String, dynamic> json) {
    return LeaderboardEntry(
      place: json['place'] as int,
      username: json['username'] as String,
      score: json['score'] as int,
      level: json['level'] as int,
      isMe: json['is_me'] as bool,
    );
  }
}
