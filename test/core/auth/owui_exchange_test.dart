import 'dart:typed_data';

import 'package:conduit_core/auth/owui_oidc.dart';
import 'package:conduit_home/owui_oidc.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<String> exchange(int status) {
    final dio = Dio()..httpClientAdapter = _Answer(status);
    return OwuiOidc(config: homeOwuiConfig, dio: dio).exchangeForOwuiJwt('t');
  }

  test('a status that refuses the token asks for another account', () async {
    // chat.e-dani.com answers 400 for an account outside the allowed group.
    for (final status in [400, 401, 403]) {
      await expectLater(
        exchange(status),
        throwsA(
          isA<OwuiLoginException>().having(
            (error) => error.accountRefused,
            'accountRefused',
            isTrue,
          ),
        ),
        reason: 'HTTP $status',
      );
    }
  });

  test('a failing or rate-limiting server is not a verdict', () async {
    for (final status in [429, 500, 502]) {
      await expectLater(
        exchange(status),
        throwsA(isNot(isA<OwuiLoginException>())),
        reason: 'HTTP $status',
      );
    }
  });
}

final class _Answer implements HttpClientAdapter {
  _Answer(this.status);

  final int status;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString('{}', status);

  @override
  void close({bool force = false}) {}
}
