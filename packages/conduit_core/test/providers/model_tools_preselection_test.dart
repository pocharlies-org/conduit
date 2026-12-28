import 'package:checks/checks.dart';
import 'package:conduit_core/auth/auth_state_manager.dart';
import 'package:conduit_core/features/tools/providers/tools_providers.dart';
import 'package:conduit_core/models/model.dart';
import 'package:conduit_core/models/tool.dart';
import 'package:conduit_core/providers/app_providers.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

const _model = Model(id: 'm', name: 'M', toolIds: ['local', 'server:mcp:x']);
const _local = Tool(id: 'local', name: 'Local');

Tool _connector({required bool authenticated}) =>
    Tool(id: 'server:mcp:x', name: 'X', authenticated: authenticated);

class _Auth extends AuthStateManager {
  @override
  Future<AuthState> build() async =>
      const AuthState(status: AuthStatus.authenticated, token: 't');
}

class _Selected extends SelectedModel {
  @override
  Model? build() => _model;
}

class _Tools extends ToolsList {
  @override
  Future<List<Tool>> build() async => [
    _local,
    _connector(authenticated: true),
  ];

  void replace(List<Tool> tools) => state = AsyncData(tools);
}

void main() {
  test('an unauthorized connector is never preselected', () async {
    final container = ProviderContainer(
      overrides: [
        authStateManagerProvider.overrideWith(_Auth.new),
        selectedModelProvider.overrideWith(_Selected.new),
        toolsListProvider.overrideWith(_Tools.new),
      ],
    );
    addTearDown(container.dispose);
    await container.read(authStateManagerProvider.future);
    await container.read(toolsListProvider.future);

    container.read(modelToolsAutoSelectionProvider);
    await pumpEventQueue();
    check(container.read(selectedToolIdsProvider))
        .deepEquals(['local', 'server:mcp:x']);

    (container.read(toolsListProvider.notifier) as _Tools).replace([
      _local,
      _connector(authenticated: false),
    ]);
    await pumpEventQueue();
    check(container.read(selectedToolIdsProvider)).deepEquals(['local']);
  });
}
