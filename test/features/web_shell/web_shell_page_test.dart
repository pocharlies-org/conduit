import 'package:checks/checks.dart';
import 'package:conduit_core/providers/app_providers.dart';
import 'package:conduit/features/web_shell/views/web_shell_page.dart';
import 'package:conduit/l10n/app_localizations.dart';
import 'package:conduit/l10n/conduit_localizations.dart';
import 'package:conduit/shared/theme/app_theme.dart';
import 'package:conduit/shared/theme/tweakcn_themes.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
