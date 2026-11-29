import 'package:checks/checks.dart';
import 'package:test/test.dart';

import 'package:conduit_core/models/server_config.dart';
import 'package:conduit_core/services/api_service.dart';
import 'package:conduit_core/services/worker_manager.dart';
import 'package:conduit_core/utils/user_avatar_utils.dart';

void main() {
  ApiService makeApi() {
    final api = ApiService(
      serverConfig: const ServerConfig(
        id: 'test',
        name: 'Test',
        url: 'http://localhost:0',
      ),
      workerManager: WorkerManager(),
      authToken: 'token-a',
    );
    addTearDown(api.dispose);
    return api;
  }

  test('an embedded picture URL wins', () {
    check(
      resolveChannelMessageAvatarUrl(
        makeApi(),
        rawUrl: 'https://cdn.example/a.png',
        userId: 'u-1',
      ),
    ).equals('https://cdn.example/a.png');
  });

  test('a message without a picture gets the server profile-image route', () {
    check(resolveChannelMessageAvatarUrl(makeApi(), userId: 'u-1')).equals(
      'http://localhost:0/api/v1/users/u-1/profile/image',
    );
    check(resolveChannelMessageAvatarUrl(makeApi(), rawUrl: '   ', userId: 'u 1'))
        .equals('http://localhost:0/api/v1/users/u%201/profile/image');
  });

  test('no picture and no sender id stays null, so initials show', () {
    check(resolveChannelMessageAvatarUrl(makeApi(), userId: '')).isNull();
    check(resolveChannelMessageAvatarUrl(makeApi())).isNull();
  });
}
