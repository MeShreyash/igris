import 'package:flutter/foundation.dart';

class AppConfig {
  const AppConfig._();

  static const String _configuredApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  static String get apiBaseUrl {
    final configured = _configuredApiBaseUrl.trim();
    if (configured.isNotEmpty) {
      return _normalizeApiBaseUrl(configured);
    }
    if (kReleaseMode) {
      throw StateError(
        'API_BASE_URL must be provided for release builds.',
      );
    }
    if (kIsWeb) {
      return 'http://127.0.0.1:8000/api/v1';
    }
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'http://10.0.2.2:8000/api/v1',
      _ => 'http://127.0.0.1:8000/api/v1',
    };
  }

  static Uri get timelineWebSocketUri {
    final apiUri = Uri.parse(apiBaseUrl);
    return apiUri.replace(
      scheme: apiUri.scheme == 'https' ? 'wss' : 'ws',
      path: '${apiUri.path}/timeline/ws',
    );
  }

  static Uri timelineWebSocketUriFor(String userId) {
    return timelineWebSocketUri.replace(
      queryParameters: {'user_id': userId},
    );
  }

  static bool get hasExplicitApiBaseUrl =>
      _configuredApiBaseUrl.trim().isNotEmpty;

  static String _normalizeApiBaseUrl(String value) {
    var normalized = value;
    while (normalized.endsWith('/')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    return normalized.endsWith('/api/v1') ? normalized : '$normalized/api/v1';
  }
}
