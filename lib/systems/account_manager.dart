import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Why signing up or in failed.
enum AccountError {
  usernameTaken,
  wrongCredentials,
  weakPassword,
  tooManyAttempts,
  noConnection,
  unknown,
}

/// The player's account: a username and a password.
///
/// Supabase identifies accounts by email, so each username is mapped to an
/// address that is never shown or written to.
class AccountManager extends ChangeNotifier {
  static const int minPasswordLength = 8;

  // ".invalid" is reserved and can never be registered, so nobody can receive
  // a password reset for a player's address.
  static const String _emailDomain = 'players.memorygrid.invalid';

  static const Duration _timeout = Duration(seconds: 15);

  // Same rule as the username check in the database
  static final RegExp _usernamePattern = RegExp(r'^[A-Za-z0-9_]{3,20}$');

  final GoTrueClient _auth;
  late final StreamSubscription<AuthState> _subscription;

  AccountManager(this._auth) {
    _subscription = _auth.onAuthStateChange.listen(
      (_) => notifyListeners(),
      // For example a failed token refresh while offline
      onError: (Object error) => debugPrint('Auth state error: $error'),
    );
  }

  static bool isValidUsername(String username) =>
      _usernamePattern.hasMatch(username);

  bool get isSignedIn => _auth.currentUser != null;

  /// Null when signed out.
  String? get userId => _auth.currentUser?.id;

  /// Null when signed out.
  String? get username {
    final user = _auth.currentUser;
    if (user == null) return null;
    return user.userMetadata?['username'] as String? ??
        user.email?.split('@').first;
  }

  /// Create an account and sign in. Returns null on success.
  Future<AccountError?> signUp(String username, String password) {
    return _attempt(() => _auth.signUp(
          email: _emailFor(username),
          password: password,
          data: {'username': username},
        ));
  }

  /// Returns null on success.
  Future<AccountError?> signIn(String username, String password) {
    return _attempt(() => _auth.signInWithPassword(
          email: _emailFor(username),
          password: password,
        ));
  }

  /// Sign out on this device. Works offline too: the local session is removed
  /// before the server is told.
  Future<void> signOut() async {
    try {
      await _auth.signOut().timeout(_timeout);
    } catch (error) {
      debugPrint('Signing out on the server failed: $error');
    }
  }

  static String _emailFor(String username) =>
      '${username.toLowerCase()}@$_emailDomain';

  Future<AccountError?> _attempt(Future<AuthResponse> Function() action) async {
    try {
      final response = await action().timeout(_timeout);
      return response.session == null ? AccountError.unknown : null;
    } on TimeoutException {
      return AccountError.noConnection;
    } on AuthException catch (error) {
      debugPrint('Account request failed: $error');
      // With a status code the server was reached but failed
      if (error is AuthRetryableFetchException && error.statusCode == null) {
        return AccountError.noConnection;
      }
      if (error.statusCode == '429') return AccountError.tooManyAttempts;
      return switch (error.code) {
        'user_already_exists' || 'email_exists' => AccountError.usernameTaken,
        'invalid_credentials' => AccountError.wrongCredentials,
        'weak_password' => AccountError.weakPassword,
        _ => AccountError.unknown,
      };
    } catch (error) {
      debugPrint('Account request failed: $error');
      return AccountError.unknown;
    }
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
