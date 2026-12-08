import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Where the app is running, sent along with feedback and sessions.
class AppInfo {
  final String platform;
  final String version;

  const AppInfo({required this.platform, required this.version});

  static Future<AppInfo> load() async {
    final info = await PackageInfo.fromPlatform();
    return AppInfo(
      platform: kIsWeb ? 'web' : defaultTargetPlatform.name,
      version: info.version,
    );
  }
}
