import 'package:flutter/foundation.dart';

/// Environment-driven runtime configuration for ReelGatha mobile and web clients.
class AppConfig {
  const AppConfig._();

  static const String _envApiUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  /// Base URL of the ReelGatha backend REST & streaming server.
  ///
  /// Override at build time with `--dart-define=API_BASE_URL=https://api.example.com`.
  static String get apiBaseUrl {
    if (_envApiUrl.trim().isNotEmpty) {
      return _envApiUrl.trim().replaceAll(RegExp(r'/+$'), '');
    }
    if (kIsWeb) {
      return 'http://localhost:4000';
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:4000';
    }
    return 'http://localhost:4000';
  }
}
