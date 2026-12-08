import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_info.dart';

/// Why feedback could not be sent.
enum FeedbackError {
  /// The database accepts a few messages per player and day.
  limitReached,

  /// No connection or a server problem: trying again may work.
  failed,
}

/// Sends messages from the signed-in player to the developer.
class FeedbackApi {
  /// Same limit as in the database, counted in Unicode code points.
  static const int maxLength = 1000;

  static const Duration _timeout = Duration(seconds: 15);

  final SupabaseClient _client;

  FeedbackApi(this._client);

  /// Returns null on success.
  Future<FeedbackError?> send(String message) async {
    try {
      final info = await AppInfo.load();
      await _client.from('feedback').insert({
        'message': message,
        'platform': info.platform,
        'app_version': info.version,
      }).timeout(_timeout);
      return null;
    } catch (error) {
      debugPrint('Sending feedback failed: $error');
      if (error is PostgrestException &&
          error.message == 'feedback_limit_reached') {
        return FeedbackError.limitReached;
      }
      return FeedbackError.failed;
    }
  }
}
