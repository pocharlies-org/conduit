import 'dart:typed_data';

import 'package:conduit_core/services/optimized_storage_service.dart';
import 'package:conduit_home/owui_oidc.dart';
import 'package:conduit_home/session_refresher.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<_Storage> renew(int exchangeStatus) async {
    final dio = Dio()..httpClientAdapter = _Server(exchangeStatus);
    final storage = _Storage();
    final jwt = await SessionRefresher(
      storage: storage,
      oidc: OwuiOidc(config: homeOwuiConfig, dio: dio),
      userId: 'user-1',
      stillCurrent: () => true,
    ).refreshOnce();
    expect(jwt, isNull);
    return storage;
  }

  test('an exchange 400 keeps the refresh token', () async {
    expect((await renew(400)).deleted, isFalse);
  });

  test('an exchange 401 drops the refresh token', () async {
    expect((await renew(401)).deleted, isTrue);
  });
}

final class _Storage extends Fake implements OptimizedStorageService {
  bool deleted = false;

  @override
  Future<String?> getRefreshToken(String userId) async => 'refresh';

  @override
  Future<void> deleteRefreshToken(String userId) async => deleted = true;
}

/// Keycloak renews; the exchange answers [exchangeStatus].
final class _Server implements HttpClientAdapter {
  _Server(this.exchangeStatus);

  final int exchangeStatus;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => options.uri == homeOwuiConfig.keycloakTokenUrl
      ? ResponseBody.fromString(
          '{"access_token": "access"}',
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        )
      : ResponseBody.fromString('{}', exchangeStatus);

  @override
  void close({bool force = false}) {}
}
