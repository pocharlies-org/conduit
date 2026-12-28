import 'dart:async';

import 'package:checks/checks.dart';
import 'package:conduit_core/auth/auth_state_manager.dart';
import 'package:conduit_core/features/auth/providers/unified_auth_providers.dart';
import 'package:conduit_core/models/model.dart';
import 'package:conduit_core/models/server_config.dart';
import 'package:conduit_core/models/server_user_settings.dart';
import 'package:conduit_core/ports/watch_link_port.dart';
import 'package:conduit_core/providers/app_providers.dart';
import 'package:conduit_core/providers/watch_link_providers.dart';
import 'package:conduit_core/services/settings_service.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

final _account = NotifierProvider<_Account, String>(_Account.new);

class _Account extends Notifier<String> {
  @override
  String build() => 'a';

  void change(String id) => state = id;
}

class _Models extends Models {
  _Models(this.next);

  /// What the catalogue of the second account does.
  final Future<List<Model>> Function() next;

  @override
  Future<List<Model>> build() => ref.watch(_account) == 'a'
      ? Future.value(const [
          Model(id: 'first', name: 'First'),
          Model(id: 'local', name: 'Local'),
          Model(id: 'server', name: 'Server'),
        ])
      : next();
}

class _Personal extends PersonalizationSettings {
  @override
  Future<ServerUserSettings> build() async =>
      const ServerUserSettings(defaultModelIds: ['server']);
}

class _Port implements WatchLinkPort {
  final published = <Map<String, String>>[];

  @override
  Future<void> publish(Map<String, String> context) async =>
      published.add(context);
}

Future<(ProviderContainer, _Port)> _start(
  Future<List<Model>> Function() next,
) async {
  final port = _Port();
  final container = ProviderContainer(
    overrides: [
      watchLinkPortProvider.overrideWithValue(port),
      authStatusProvider.overrideWithValue(AuthStatus.authenticated),
      authTokenProvider3.overrideWith(
        (ref) => 'token.of.${ref.watch(_account)}',
      ),
      reviewerModeProvider.overrideWithValue(false),
      activeServerProvider.overrideWith((ref) async {
        final id = ref.watch(_account);
        return ServerConfig(id: id, name: id, url: 'https://chat.example.com');
      }),
      appSettingsProvider.overrideWithValue(
        const AppSettings(defaultModel: 'local'),
      ),
      modelsProvider.overrideWith(() => _Models(next)),
      personalizationSettingsProvider.overrideWith(_Personal.new),
    ],
  );
  addTearDown(container.dispose);
  container.listen(watchLinkCoordinatorProvider, (_, _) {});
  await _settle(container);
  return (container, port);
}

Future<void> _settle(ProviderContainer container) async {
  for (var i = 0; i < 5; i++) {
    await container.pump();
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  test('the server default wins over the local one', () async {
    final (_, port) = await _start(() async => const []);

    check(port.published.last)['model'].equals('server');
  });

  for (final (name, next) in [
    ('reloading', () => Completer<List<Model>>().future),
    ('failed', () => Future<List<Model>>.error(StateError('no catalogue'))),
  ]) {
    test('no model of the old account while the new one is $name', () async {
      final (container, port) = await _start(next);
      final before = port.published.length;

      container.read(_account.notifier).change('b');
      await _settle(container);

      final after = port.published.skip(before).toList();
      check(after).isNotEmpty();
      check(after.where((context) => context.containsKey('model'))).isEmpty();
    });
  }
}
