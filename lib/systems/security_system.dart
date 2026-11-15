import 'package:flutter/services.dart';

class SecuritySystem {
  static const _channel = MethodChannel('com.memorygrid/security');

  /// Set the window security flag to block screenshots and recording.
  static Future<void> setSecure(bool secure) async {
    try {
      await _channel.invokeMethod('setSecure', secure);
    } catch (e) {
      // Safely ignore on unsupported platforms (like Web or Desktop)
    }
  }
}
