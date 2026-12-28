import 'package:riverpod/riverpod.dart';

import '../auth/auth_state_manager.dart';
import '../features/auth/providers/unified_auth_providers.dart';
import '../models/model.dart';
import '../models/server_config.dart';
import '../ports/watch_link_port.dart';
import '../services/settings_service.dart';
import 'app_providers.dart';

/// Bound by the iOS host; null where no watch can be paired.
final watchLinkPortProvider = Provider<WatchLinkPort?>((ref) => null);

/// The complete state for the watch, in one of three shapes: `ok` with the
/// active account's credential, `signedOut`, or `unsupported`.
///
/// Only the access token travels: no refresh token, password, API key, custom
/// header or client certificate, and only to an `https` Open WebUI server with
/// a publicly trusted certificate (DGX-2615, security note).
Map<String, String> watchLinkContext({
  required ServerConfig? server,
  required String? token,
  required bool authenticated,
  required String? modelId,
}) {
  const signedOut = {'v': '1', 'status': 'signedOut'};
  const unsupported = {'v': '1', 'status': 'unsupported'};
  if (server == null || !authenticated || token == null || token.isEmpty) {
    return signedOut;
  }
  final uri = Uri.tryParse(server.url);
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      server.customHeaders.isNotEmpty ||
      server.allowSelfSignedCertificates ||
      server.mtlsCertificateChainPem != null ||
      server.mtlsPrivateKeyPem != null ||
      // Anything but a session JWT (an API key, say) does not expire.
      token.split('.').length != 3) {
    return unsupported;
  }
  if (modelId == null) return signedOut;
  return {
    'v': '1',
    'status': 'ok',
    'url': server.url,
    'account': server.id,
    'token': token,
    'model': modelId,
  };
}

/// The account's default model, only if the server itself offers it.
String? _watchModelId(Ref ref) {
  final catalog = ref.watch(modelsProvider);
  // While it reloads, or after a failed reload, it still holds the previous list.
  if (catalog.isLoading || catalog.hasError) return null;
  final models = catalog.value ?? const <Model>[];
  if (models.isEmpty) return null;
  final personal = ref.watch(personalizationSettingsProvider);
  // Server default first, as the model selector does. Never one still reloading.
  final preferred =
      (personal.isLoading ? null : personal.asData?.value.defaultModelId) ??
      ref.watch(appSettingsProvider.select((settings) => settings.defaultModel));
  return models.any((model) => model.id == preferred)
      ? preferred
      : models.first.id;
}

/// Republishes whenever the active account, its session or its token change,
/// so no sign-out button has to know about the watch.
final watchLinkCoordinatorProvider = Provider<void>((ref) {
  final port = ref.watch(watchLinkPortProvider);
  if (port == null) return;
  final status = ref.watch(authStatusProvider);
  // Nothing is known yet at launch: keep what the watch already has.
  if (status == AuthStatus.initial || status == AuthStatus.loading) return;
  final server = ref.watch(activeServerProvider);
  final authenticated =
      status == AuthStatus.authenticated &&
      !server.isLoading &&
      !ref.watch(reviewerModeProvider);
  port.publish(
    watchLinkContext(
      server: server.asData?.value,
      token: ref.watch(authTokenProvider3),
      authenticated: authenticated,
      modelId: authenticated ? _watchModelId(ref) : null,
    ),
  );
});
