import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/game_record.dart';
import '../core/leaderboard_entry.dart';
import 'game_recorder.dart';

/// What the server did with a submitted game.
enum SubmitResult {
  /// Stored, now or by an earlier attempt.
  stored,

  /// The data is invalid and will never be accepted.
  rejected,

  /// The server does not know the rules this game was played under yet.
  unsupported,
}

/// Database calls for games and the leaderboard, as the signed-in player.
/// Anything that may work later, such as a missing connection, is thrown.
class GameApi {
  static const Duration _timeout = Duration(seconds: 15);

  final SupabaseClient _client;

  GameApi(this._client);

  Future<SubmitResult> submit(GameRecord game) async {
    try {
      await _client.rpc<void>('submit_game', params: {
        'p_id': game.id,
        'p_score': game.score,
        'p_level': game.level,
        'p_started_at': game.startedAt.toIso8601String(),
        'p_utc_offset_minutes': game.utcOffsetMinutes,
        'p_duration_ms': game.durationMs,
        'p_end_reason': game.endReason?.name,
        'p_rules_version': game.rulesVersion,
      }).timeout(_timeout);
      return SubmitResult.stored;
    } on PostgrestException catch (error) {
      if (error.message == 'unknown_rules_version') {
        return SubmitResult.unsupported;
      }
      final code = error.code ?? '';
      // Postgres: invalid value (class 22), missing value, failed check
      final isInvalid = code.length == 5 && code.startsWith('22') ||
          code == '23502' ||
          code == '23514';
      if (isInvalid) return SubmitResult.rejected;
      rethrow;
    }
  }

  /// The player's best score on the server, or null without any valid game.
  Future<int?> fetchBestScore() async {
    // Row level security limits this to the player's own games
    final rows = await _client
        .from('games')
        .select('score')
        .eq('rules_version', GameRecorder.rulesVersion)
        .eq('is_suspicious', false)
        .order('score', ascending: false)
        .limit(1)
        .timeout(_timeout);
    return rows.isEmpty ? null : rows.first['score'] as int;
  }

  /// The top 100, plus the player's own entry if it is further down.
  Future<List<LeaderboardEntry>> fetchLeaderboard({required bool weekly}) async {
    final rows = await _client.rpc<List<dynamic>>('get_leaderboard', params: {
      'p_weekly': weekly,
      'p_rules_version': GameRecorder.rulesVersion,
    }).timeout(_timeout);
    return rows
        .map((row) => LeaderboardEntry.fromJson(row as Map<String, dynamic>))
        .toList();
  }
}
