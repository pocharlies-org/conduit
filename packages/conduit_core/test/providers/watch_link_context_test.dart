import 'package:checks/checks.dart';
import 'package:conduit_core/models/server_config.dart';
import 'package:conduit_core/providers/watch_link_providers.dart';
import 'package:test/test.dart';

void main() {
  const server = ServerConfig(
    id: 'account-a',
    name: 'Chat',
    url: 'https://chat.example.com',
    apiKey: 'sk-secret',
  );

  Map<String, String> context({
    ServerConfig? of = server,
    String? token = 'aaa.bbb.ccc',
    bool authenticated = true,
  }) => watchLinkContext(
    server: of,
    token: token,
    authenticated: authenticated,
    modelId: 'gpt',
  );

  test('sends the access token and no other secret', () {
    check(context()).deepEquals({
      'v': '1',
      'status': 'ok',
      'url': 'https://chat.example.com',
      'account': 'account-a',
      'token': 'aaa.bbb.ccc',
      'model': 'gpt',
    });
  });

  test('clears on sign-out and follows an account switch', () {
    const signedOut = {'v': '1', 'status': 'signedOut'};
    check(context(authenticated: false)).deepEquals(signedOut);
    check(context(of: null)).deepEquals(signedOut);
    check(context(of: server.copyWith(id: 'account-b')))['account']
        .equals('account-b');
  });

  test('servers the watch cannot honour get no token', () {
    const unsupported = {'v': '1', 'status': 'unsupported'};
    for (final other in [
      server.copyWith(url: 'http://chat.example.com'),
      server.copyWith(customHeaders: {'X-Proxy': '1'}),
      server.copyWith(allowSelfSignedCertificates: true),
      server.copyWith(mtlsCertificateChainPem: 'pem'),
      server.copyWith(mtlsPrivateKeyPem: 'pem'),
    ]) {
      check(context(of: other)).deepEquals(unsupported);
    }
    check(context(token: 'sk-api-key')).deepEquals(unsupported);
  });
}
