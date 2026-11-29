import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class SecuritySystem {
  static const _channel = MethodChannel('com.memorygrid/security');

  /// Run a debug/profile build with `--dart-define=ALLOW_CAPTURE=true` to leave
  /// screenshots enabled, e.g. when recording the game for the README.
  /// Release builds always block capture, regardless of this flag.
  static const bool _allowCapture =
      !kReleaseMode && bool.fromEnvironment('ALLOW_CAPTURE');

  /// Set the window security flag to block screenshots and recording.
  static Future<void> setSecure(bool secure) async {
    if (_allowCapture) return;
    try {
      await _channel.invokeMethod('setSecure', secure);
    } catch (e) {
      // Safely ignore on unsupported platforms (like Web or Desktop)
    }
  }
}
