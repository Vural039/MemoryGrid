import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/session_record.dart';
import 'database_errors.dart';

/// Stores the signed-in player's sessions in the database.
class SessionApi {
  static const Duration _timeout = Duration(seconds: 15);

  final SupabaseClient _client;

  SessionApi(this._client);

  /// Create the session or update when it was last seen. Returns false if the
  /// data will never be accepted; anything that may work later is thrown.
  Future<bool> save(SessionRecord session) async {
    final lastSeenAt = session.lastSeenAt.toIso8601String();
    try {
      // Players may only change last_seen_at, so an existing row is left alone
      // here and updated separately.
      if (session.sentDurationMs == null) {
        await _client.from('sessions').upsert({
          'id': session.id,
          'started_at': session.startedAt.toIso8601String(),
          'last_seen_at': lastSeenAt,
          'utc_offset_minutes': session.utcOffsetMinutes,
          'platform': session.platform,
          'app_version': session.appVersion,
        }, onConflict: 'id', ignoreDuplicates: true).timeout(_timeout);
      }
      // Also after creating: an earlier attempt may have arrived unnoticed
      if (session.durationMs > 0) {
        await _client
            .from('sessions')
            .update({'last_seen_at': lastSeenAt})
            .eq('id', session.id)
            .timeout(_timeout);
      }
      return true;
    } on PostgrestException catch (error) {
      if (isInvalidData(error)) return false;
      rethrow;
    }
  }
}
