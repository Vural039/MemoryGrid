import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
      final info = await PackageInfo.fromPlatform();
      await _client.from('feedback').insert({
        'message': message,
        'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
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
