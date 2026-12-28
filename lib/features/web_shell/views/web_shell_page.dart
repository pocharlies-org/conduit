import 'package:conduit_core/providers/app_providers.dart';
import 'package:conduit/l10n/app_localizations.dart';
import 'package:conduit/platform/webview_cookie_helper.dart';
import 'package:conduit/shared/widgets/conduit_components.dart';
import 'package:conduit/shared/widgets/platform_ui/platform_ui.dart';
import 'package:conduit/shared/widgets/platform_ui/vocabulary.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Whether `candidate` stays inside the instance served at `base`.
bool webShellIsInternal(String candidate, String base) {
  final host = Uri.tryParse(candidate)?.host;
  return host != null && host.isNotEmpty && host == Uri.tryParse(base)?.host;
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

/// The real Open WebUI web inside the app, so everything the web does works
/// without a native port. The page signs in on its own and the webview keeps
/// that session; the app never hands it the native token (Open WebUI 0.14
/// does not open a web session from one). Links to another host
/// leave through the system browser instead of stranding the app, except the
/// identity provider of a sign-in under way, which has to return here.
class WebShellPage extends ConsumerStatefulWidget {
  const WebShellPage({super.key});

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
          : _WebShellWebView(baseUrl: baseUrl),
    );
  }
}

class _WebShellWebView extends StatefulWidget {
  const _WebShellWebView({required this.baseUrl});

  final String baseUrl;

  @override
  State<_WebShellWebView> createState() => _WebShellWebViewState();
}

class _WebShellWebViewState extends State<_WebShellWebView> {
  String? _signInHost;

  @override
  Widget build(BuildContext context) {
    return InAppWebView(
      initialUrlRequest: URLRequest(url: WebUri(widget.baseUrl)),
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
