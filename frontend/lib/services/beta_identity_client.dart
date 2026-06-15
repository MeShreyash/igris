import 'package:http/http.dart' as http;

import '../core/beta_identity.dart';

class BetaIdentityClient extends http.BaseClient {
  BetaIdentityClient(this._inner);

  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.putIfAbsent(
      'X-Igris-User-Id',
      () => BetaIdentity.userId,
    );
    return _inner.send(request);
  }

  @override
  void close() {
    _inner.close();
    super.close();
  }
}
