import 'package:checks/checks.dart';
import 'package:conduit/platform/flutter_key_value_store.dart';
import 'package:conduit_core/models/server_config.dart';
import 'package:conduit_core/persistence/persistence_keys.dart';
import 'package:conduit_core/persistence/preferences_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:conduit_core/providers/app_providers.dart';
import 'package:conduit_core/ports/cookie_jar_port.dart';
import 'package:conduit_core/providers/host_ports.dart';
import 'package:conduit_core/services/api_service.dart';
import 'package:conduit/features/web_shell/views/web_shell_page.dart';
import 'package:conduit/l10n/app_localizations.dart';
import 'package:conduit/l10n/conduit_localizations.dart';
import 'package:conduit/platform/webview_cookie_helper.dart';
import 'package:conduit/shared/theme/app_theme.dart';
import 'package:conduit/shared/theme/tweakcn_themes.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Api extends Fake implements ApiService {
  @override
  String get baseUrl => 'https://chat.example';
}

/// Records what the shell hands the webview. Anything else it asks of the
/// plugin, the cookie store included, is unimplemented and fails the test.
class _WebViewPlatform extends InAppWebViewPlatform {
  PlatformInAppWebViewWidgetCreationParams? params;

  @override
  PlatformInAppWebViewWidget createPlatformInAppWebViewWidget(
    PlatformInAppWebViewWidgetCreationParams params,
  ) {
    this.params = params;
    return _WebView(params);
  }
}

class _CookieJar extends NullCookieJarPort {
  _CookieJar({this.purges = true});

  final bool purges;
  int cleared = 0;

  @override
  Future<bool> clearAll() async {
    cleared++;
    return purges;
  }
}

/// Opens the shell on [account], with the web session last held by [owner].
Future<_WebViewPlatform> _open(
  WidgetTester tester,
  _CookieJar jar, {
  String? owner,
  String account = 'b',
}) async {
  SharedPreferences.setMockInitialValues({
    PreferenceKeys.webShellSessionOwner: ?owner,
  });
  PreferencesStore.debugOverride(await FlutterKeyValueStore.load());
  addTearDown(PreferencesStore.debugReset);
  final platform = _WebViewPlatform();
  InAppWebViewPlatform.instance = platform;
  debugIsWebViewSupportedOverride = true;
  addTearDown(() => debugIsWebViewSupportedOverride = null);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiServiceProvider.overrideWith((ref) => _Api()),
        activeServerProvider.overrideWith(
          (ref) async => ServerConfig(
            id: account,
            name: account,
            url: 'https://chat.example',
          ),
        ),
        cookieJarProvider.overrideWithValue(jar),
      ],
      child: MaterialApp(
        theme: AppTheme.light(TweakcnThemes.t3Chat),
        localizationsDelegates: conduitLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const WebShellPage(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return platform;
}

class _WebView extends PlatformInAppWebViewWidget {
  _WebView(super.params) : super.implementation();

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();

  @override
  T controllerFromPlatform<T>(PlatformInAppWebViewController controller) =>
      throw UnimplementedError();

  @override
  void dispose() {}
}

void main() {
  testWidgets('the shell hands the page no credential of the app', (
    tester,
  ) async {
    final platform = await _open(tester, _CookieJar());

    final params = platform.params!;
    final request = params.initialUrlRequest!;
    check(request.url.toString()).equals('https://chat.example');
    check(request.headers).isNull();
    check(params.initialUserScripts).isNull();
    check(params.onWebViewCreated).isNull();
  });

  test('the shell stays inside the instance host and leaves for anything else', () {
    check(
      webShellIsInternal(
        'https://chat.lan.e-dani.com/c/1?x=2',
        'https://chat.lan.e-dani.com',
      ),
    ).isTrue();
    check(
      webShellIsInternal('https://otra.example/x', 'https://chat.lan.e-dani.com'),
    ).isFalse();
    check(webShellIsInternal('no-es-una-url', 'https://chat.lan.e-dani.com'))
        .isFalse();
  });

  test('only a /s/ link of the instance opens as a shared chat', () {
    const base = 'https://chat.example';
    check(webShellShareId('$base/s/abc', base)).equals('abc');
    check(webShellShareId('https://otra.example/s/abc', base)).isNull();
    check(webShellShareId('$base/c/abc', base)).isNull();
    check(webShellShareId('$base/s/', base)).isNull();
    check(webShellShareId('$base/s/abc', null)).isNull();
  });

  test('camera and microphone are granted to the instance only', () {
    const base = 'https://chat.example';
    final media = [PermissionResourceType.CAMERA_AND_MICROPHONE];
    check(webShellPermissionAction(base, base, media))
        .equals(PermissionResponseAction.GRANT);
    check(webShellPermissionAction('https://otra.example', base, media))
        .equals(PermissionResponseAction.DENY);
    check(
      webShellPermissionAction(base, base, [PermissionResourceType.MIDI_SYSEX]),
    ).isNull();
  });

  test('a connector sign-in stays in the shell until it comes back', () {
    const base = 'https://chat.example';
    String authorize(String host, String back) =>
        'https://$host/auth?redirect_uri=${Uri.encodeComponent(back)}';
    const callback = '$base/oauth/clients/x/callback';
    const issuer = 'auth-next.e-dani.com';
    final started = webShellSignInHost(
      authorize(issuer, callback),
      base,
      null,
    );
    check(started).equals(issuer);
    check(webShellSignInHost('https://$issuer/login', base, started))
        .equals(issuer);
    check(webShellSignInHost('https://third.example/x', base, started))
        .equals(issuer);
    check(webShellSignInHost(callback, base, started)).isNull();
    check(
      webShellSignInHost(authorize('evil.example', callback), base, null),
    ).isNull();
    check(
      webShellSignInHost(
        authorize(issuer, 'https://third.example/oauth/callback'),
        base,
        null,
      ),
    ).isNull();
  });

  testWidgets('the web session of another account is purged first', (
    tester,
  ) async {
    final jar = _CookieJar();
    final platform = await _open(tester, jar, owner: 'a');

    check(jar.cleared).equals(1);
    check(platform.params).isNotNull();
    check(PreferencesStore.getString(PreferenceKeys.webShellSessionOwner))
        .equals('b');
  });

  testWidgets('the account keeps its own web session', (tester) async {
    final jar = _CookieJar();
    final platform = await _open(tester, jar, owner: 'b');

    check(jar.cleared).equals(0);
    check(platform.params).isNotNull();
  });

  testWidgets('the page stays closed while another session is not purged', (
    tester,
  ) async {
    final platform = await _open(
      tester,
      _CookieJar(purges: false),
      owner: 'a',
    );

    check(platform.params).isNull();
    check(PreferencesStore.getString(PreferenceKeys.webShellSessionOwner))
        .equals('a');
    expect(find.text('Something went wrong. Please try again.'), findsOneWidget);
  });

  testWidgets('without a server the shell says so instead of a blank page', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiServiceProvider.overrideWith((ref) => null)],
        child: MaterialApp(
          theme: AppTheme.light(TweakcnThemes.t3Chat),
          localizationsDelegates: conduitLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const WebShellPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No server to open'), findsOneWidget);
  });
}
