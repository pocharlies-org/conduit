import 'package:checks/checks.dart';
import 'package:conduit_core/providers/app_providers.dart';
import 'package:conduit/features/web_shell/views/web_shell_page.dart';
import 'package:conduit/l10n/app_localizations.dart';
import 'package:conduit/l10n/conduit_localizations.dart';
import 'package:conduit/shared/theme/app_theme.dart';
import 'package:conduit/shared/theme/tweakcn_themes.dart';
import 'package:material_ui/material_ui.dart';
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

  test('a connector sign-in stays in the shell until it comes back', () {
    const base = 'https://chat.example';
    const authorize =
        'https://id.example/auth?redirect_uri='
        'https%3A%2F%2Fchat.example%2Foauth%2Fclients%2Fx%2Fcallback';
    final started = webShellSignInHost(authorize, base, null);
    check(started).equals('id.example');
    check(webShellSignInHost('https://id.example/login', base, started))
        .equals('id.example');
    check(webShellSignInHost('https://third.example/x', base, started))
        .equals('id.example');
    check(webShellSignInHost('$base/oauth/clients/x/callback', base, started))
        .isNull();
    check(
      webShellSignInHost(
        'https://id.example/auth?redirect_uri='
        'https%3A%2F%2Fthird.example%2Foauth%2Fcallback',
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
