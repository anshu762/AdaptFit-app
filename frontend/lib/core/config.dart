import 'package:flutter/foundation.dart';

/// Backend base URL. Override at build time:
///   flutter run --dart-define=API_BASE_URL=https://your-api.example.com
String apiBaseUrl() {
  const fromEnv = String.fromEnvironment('API_BASE_URL');
  if (fromEnv.isNotEmpty) return fromEnv;
  if (kIsWeb) return 'http://localhost:4000';
  if (defaultTargetPlatform == TargetPlatform.android) {
    return 'http://10.0.2.2:4000'; // Android emulator -> host machine
  }
  return 'http://localhost:4000';
}

const String appVersion = '1.0.0';
