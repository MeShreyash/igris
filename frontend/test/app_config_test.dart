import 'package:flutter_test/flutter_test.dart';
import 'package:igris/core/app_config.dart';

void main() {
  test('derived timeline WebSocket URL uses the API host and version path', () {
    final uri = AppConfig.timelineWebSocketUri;

    expect(uri.path, endsWith('/api/v1/timeline/ws'));
    expect(uri.scheme, anyOf('ws', 'wss'));
  });
}
