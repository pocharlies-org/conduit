import 'dart:async';

import 'package:conduit_core/auth/auth_state_manager.dart';
import 'package:conduit_core/features/chat/utils/chat_share_url.dart';
import 'package:conduit_core/navigation/routes.dart';
import 'package:conduit_core/providers/app_providers.dart';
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

/// The shell's route for a shared chat. It takes the id, never a URL: the
/// shell carries the session cookie.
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

/// The real Open WebUI web inside the app: it loads the current server with
/// the app's own session (the `token` cookie carries the native JWT), so
/// everything the web does works without a native port. Links to another host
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
    final token = ref.watch(authStateManagerProvider).asData?.value.token;
    final ready =
        isWebViewSupported &&
        baseUrl != null &&
        token != null &&
        token.isNotEmpty;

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
              token: token,
              noteId: widget.noteId,
              shareId: widget.shareId,
            ),
    );
  }
}

class _WebShellWebView extends StatefulWidget {
  const _WebShellWebView({
    required this.baseUrl,
    required this.token,
    this.noteId,
    this.shareId,
  });

  final String baseUrl;
  final String token;
  final String? noteId;
  final String? shareId;

  @override
  State<_WebShellWebView> createState() => _WebShellWebViewState();
}

class _WebShellWebViewState extends State<_WebShellWebView> {
  String? _signInHost;

  // shortcut: the session cookie is written when the shell opens; a JWT that
  // rotates while the shell stays open is picked up on the next open.
  Future<void> _prepareAndLoad(InAppWebViewController controller) async {
    await CookieManager().setCookie(
      url: WebUri(widget.baseUrl),
      name: 'token',
      value: widget.token,
      path: '/',
    );
    if (!mounted) return;
    final shareId = widget.shareId;
    final target = shareId == null
        ? webShellStartUrl(widget.baseUrl, widget.noteId)
        : buildChatShareUri(
            serverUrl: widget.baseUrl,
            shareId: shareId,
          ).toString();
    await controller.loadUrl(urlRequest: URLRequest(url: WebUri(target)));
  }

  @override
  Widget build(BuildContext context) {
    return InAppWebView(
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
      onWebViewCreated: (controller) {
        unawaited(_prepareAndLoad(controller));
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
