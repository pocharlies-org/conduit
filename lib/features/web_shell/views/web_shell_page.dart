import 'package:conduit_core/features/chat/utils/chat_share_url.dart';
import 'package:conduit_core/navigation/routes.dart';
import 'package:conduit_core/persistence/persistence_keys.dart';
import 'package:conduit_core/persistence/preferences_store.dart';
import 'package:conduit_core/providers/app_providers.dart';
import 'package:conduit_core/providers/host_ports.dart';
import 'package:conduit_core/utils/debug_logger.dart';
import 'package:conduit/l10n/app_localizations.dart';
import 'package:conduit/platform/webview_cookie_helper.dart';
import 'package:conduit/shared/widgets/conduit_components.dart';
import 'package:conduit/shared/widgets/platform_ui/platform_ui.dart';
import 'package:conduit/shared/widgets/platform_ui/vocabulary.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';

/// Whether `candidate` stays inside the instance served at `base`.
bool webShellIsInternal(String candidate, String base) {
  final host = Uri.tryParse(candidate)?.host;
  return host != null && host.isNotEmpty && host == Uri.tryParse(base)?.host;
}

/// The page the shell opens on: the server home, or one note.
String webShellStartUrl(String base, String? noteId) {
  if (noteId == null || noteId.isEmpty) return base;
  final root = base.endsWith('/') ? base.substring(0, base.length - 1) : base;
  return '$root/notes/${Uri.encodeComponent(noteId)}';
}

/// The only identity providers a sign-in may show inside the shell, which has
/// no address bar. Exact hosts: other subdomains serve content of their own.
const webShellSignInHosts = {'auth-next.e-dani.com'};

/// Host of the identity provider of a sign-in under way, or null. A sign-in
/// starts at an https URL of an allowed provider whose `redirect_uri` comes
/// back to the instance.
String? webShellSignInHost(String candidate, String base, String? current) {
  if (webShellIsInternal(candidate, base)) return null;
  final uri = Uri.tryParse(candidate);
  if (uri == null || uri.scheme != 'https') return current;
  final back = uri.queryParameters['redirect_uri'] ?? '';
  final path = Uri.tryParse(back)?.path ?? '';
  final returns = path.startsWith('/oauth/') || path.startsWith('/oauth2/');
  return returns &&
          webShellIsInternal(back, base) &&
          webShellSignInHosts.contains(uri.host)
      ? uri.host
      : current;
}

/// The share id of a `/s/{id}` link of the instance served at `base`, or null.
String? webShellShareId(String link, String? base) {
  if (base == null || !webShellIsInternal(link, base)) return null;
  final path = Uri.parse(link).pathSegments;
  return path.length == 2 && path.first == 's' && path.last.isNotEmpty
      ? path.last
      : null;
}

/// The shell's route for a shared chat. It takes the id, never a URL.
String webShellShareRoute(String shareId) =>
    Uri(path: Routes.web, queryParameters: {'share': shareId}).toString();

/// What the shell answers to a page asking for a device: camera and
/// microphone for the instance only, nothing for another origin. Null leaves
/// any other request of the instance to the platform default.
PermissionResponseAction? webShellPermissionAction(
  String origin,
  String base,
  List<PermissionResourceType> resources,
) {
  if (!webShellIsInternal(origin, base)) return PermissionResponseAction.DENY;
  final media = [
    PermissionResourceType.CAMERA,
    PermissionResourceType.MICROPHONE,
    PermissionResourceType.CAMERA_AND_MICROPHONE,
  ];
  return resources.isNotEmpty && resources.every(media.contains)
      ? PermissionResponseAction.GRANT
      : null;
}

/// The real Open WebUI web inside the app, so everything the web does works
/// without a native port. The page signs in on its own and the webview keeps
/// that session; the app never hands it the native token (Open WebUI 0.14
/// does not open a web session from one). Links to another host
/// leave through the system browser instead of stranding the app, except the
/// identity provider of a sign-in under way, which has to return here.
class WebShellPage extends ConsumerStatefulWidget {
  const WebShellPage({super.key, this.noteId, this.shareId});

  /// Opens this note instead of the home page. An id, never a URL: the shell
  /// carries the session cookie.
  final String? noteId;

  /// Opens this shared chat instead of the home page.
  final String? shareId;

  @override
  ConsumerState<WebShellPage> createState() => _WebShellPageState();
}

class _WebShellPageState extends ConsumerState<WebShellPage> {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final baseUrl = ref.watch(apiServiceProvider)?.baseUrl;
    final ready = isWebViewSupported && baseUrl != null;

    return AdaptiveScaffold(
      appBar: AdaptiveAppBar(
        title: l10n.webShellTitle,
        leading: ConduitIconButton(
          icon: CupertinoIcons.back,
          tooltip: l10n.back,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: !ready
          ? ConduitEmptyState(
              icon: CupertinoIcons.globe,
              title: l10n.webShellNoServer,
              message: '',
              isCompact: true,
            )
          : _WebShellWebView(
              baseUrl: baseUrl,
              noteId: widget.noteId,
              shareId: widget.shareId,
            ),
    );
  }
}

class _WebShellWebView extends ConsumerStatefulWidget {
  const _WebShellWebView({required this.baseUrl, this.noteId, this.shareId});

  final String baseUrl;
  final String? noteId;
  final String? shareId;

  @override
  ConsumerState<_WebShellWebView> createState() => _WebShellWebViewState();
}

class _WebShellWebViewState extends ConsumerState<_WebShellWebView> {
  String? _signInHost;

  late final Future<bool> _cleared = _claimWebSession();

  /// The web session belongs to the account that opened it: any other one,
  /// however it became active, starts from an empty store. The page must not
  /// load while a purge is under way, or after one failed.
  Future<bool> _claimWebSession() async {
    final jar = ref.read(cookieJarProvider);
    try {
      final account = (await ref.read(activeServerProvider.future))?.id;
      if (account == null) return false;
      final owner = PreferencesStore.getString(
        PreferenceKeys.webShellSessionOwner,
      );
      if (owner == account) return await jar.completePendingClear();
      if (!await jar.clearAll()) return false;
      await PreferencesStore.put(PreferenceKeys.webShellSessionOwner, account);
      return true;
    } catch (error) {
      DebugLogger.warning(
        'web-shell-session-claim-failed',
        scope: 'web-shell',
        data: {'errorType': error.runtimeType.toString()},
      );
      return false;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: _cleared,
    builder: (context, snapshot) => switch (snapshot.data) {
      null => const SizedBox.shrink(),
      false => ConduitEmptyState(
        icon: CupertinoIcons.globe,
        title: AppLocalizations.of(context)!.errorMessage,
        message: '',
        isCompact: true,
      ),
      true => _webView(),
    },
  );

  Widget _webView() {
    final shareId = widget.shareId;
    return InAppWebView(
      initialUrlRequest: URLRequest(
        url: WebUri(
          shareId == null
              ? webShellStartUrl(widget.baseUrl, widget.noteId)
              : buildChatShareUri(
                  serverUrl: widget.baseUrl,
                  shareId: shareId,
                ).toString(),
        ),
      ),
      // The voice call plays replies on its own and shows the camera in place.
      initialSettings: InAppWebViewSettings(
        allowsInlineMediaPlayback: true,
        mediaPlaybackRequiresUserGesture: false,
      ),
      onPermissionRequest: (controller, request) async {
        var action = webShellPermissionAction(
          request.origin.toString(),
          widget.baseUrl,
          request.resources,
        );
        if (action == null) return null;
        // Android hands the page only what the app itself already holds.
        if (action == PermissionResponseAction.GRANT &&
            defaultTargetPlatform == TargetPlatform.android) {
          final granted = await [
            if (request.resources.contains(PermissionResourceType.CAMERA))
              Permission.camera,
            if (request.resources.contains(PermissionResourceType.MICROPHONE))
              Permission.microphone,
          ].request();
          if (!granted.values.every((status) => status.isGranted)) {
            action = PermissionResponseAction.DENY;
          }
        }
        return PermissionResponse(
          resources: request.resources,
          action: action,
        );
      },
      shouldOverrideUrlLoading: (controller, action) async {
        final url = action.request.url;
        if (url == null) return NavigationActionPolicy.ALLOW;
        _signInHost = webShellSignInHost(
          url.toString(),
          widget.baseUrl,
          _signInHost,
        );
        if (webShellIsInternal(url.toString(), widget.baseUrl) ||
            (url.scheme == 'https' && url.host == _signInHost)) {
          return NavigationActionPolicy.ALLOW;
        }
        if (await canLaunchUrl(url)) {
          await launchUrl(url, mode: LaunchMode.externalApplication);
        }
        return NavigationActionPolicy.CANCEL;
      },
    );
  }
}
