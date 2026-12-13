import 'package:flutter/foundation.dart';

/// Runtime configuration. Override the API with
/// `flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000`.
class Env {
  const Env._();

  static const _apiOverride = String.fromEnvironment('API_BASE_URL');

  static String get apiBaseUrl {
    if (_apiOverride.isNotEmpty) return _apiOverride;
    if (kIsWeb) return 'http://localhost:8000';
    // The Android emulator reaches the host machine through 10.0.2.2.
    if (defaultTargetPlatform == TargetPlatform.android) return 'http://10.0.2.2:8000';
    return 'http://localhost:8000';
  }

  static String get wsBaseUrl => apiBaseUrl.replaceFirst(RegExp('^http'), 'ws');

  /// Media fields may come back relative (e.g. `/media/x.jpg`).
  static String? mediaUrl(String? url) {
    if (url == null || url.isEmpty) return null;
    if (url.startsWith('http')) return url;
    return '$apiBaseUrl$url';
  }
}
