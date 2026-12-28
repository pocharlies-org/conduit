# Building Conduit

Everything needed to build, run, and verify Conduit from source. If you only
want to *use* the app, install it from the
[App Store](https://apps.apple.com/us/app/conduit-open-webui-client/id6749840287)
or [Google Play](https://play.google.com/store/apps/details?id=app.cogwheel.conduit)
instead.

## Requirements

| | |
| --- | --- |
| Flutter SDK | Flutter `3.47.0` or newer, with Dart `3.13.0` or newer |
| Android | Java 17+, AGP 9.1.0, KGP 2.4.0, Gradle 9.3.1, Android SDK 36, Android 7.0+ (API 24) at runtime |
| iOS | Xcode with an iOS 16.0+ deployment target |
| Backend | An Open WebUI instance |

## Clone

```bash
git clone --recursive https://github.com/cogwheel0/conduit.git
cd conduit
```

`--recursive` matters. Conduit vendors three submodules:

- `third_party/mermaid`: the native Mermaid renderer packages
  (`mermaid_core`, `mermaid_flutter`), referenced by path from `pubspec.yaml`.
  Without it, `flutter pub get` fails.
- `third_party/katex`: KaTeX assets for math rendering.
- `openwebui-src`: a vendored Open WebUI checkout used **only** as an API
  reference. It is not built or shipped.

For an existing clone:

```bash
git submodule update --init --recursive
```

## Run

```bash
flutter pub get
dart run build_runner build
XCODE_XCCONFIG_FILE="$PWD/ios/Flutter/ArmOnly.xcconfig" flutter run -d ios
# or
flutter run -d android
```

`dart run build_runner build` is not optional. Riverpod providers, Freezed
models, JSON serialization, Drift tables, and Pigeon bindings all generate into
`*.g.dart` / `*.freezed.dart` files that are **git-ignored**. A fresh clone or a
new worktree has none of them, so the analyzer will report hundreds of errors
until codegen runs. If you see missing-symbol errors that look impossible, run
codegen before you start debugging.

The iOS simulator build targets Apple Silicon only. The `XCODE_XCCONFIG_FILE`
setting excludes x86_64 from Swift packages as well as the app and extensions.
Use an ARM emulator or device for Android development.

Pigeon remains pinned separately because its analyzer constraint does not
overlap the Dart 3.13-compatible Riverpod and Freezed generators. Install its
isolated tool dependencies before regenerating platform bindings:

```bash
dart pub get --directory tool/pigeon_codegen
dart tool/pigeon_codegen/bin/generate.dart
```

`vad` 0.0.8 still declares Record 6.x support. The root pubspec temporarily
pins VAD and overrides `record` to 7.1.1; Conduit passes VAD a PCM stream owned
by `VoiceInputService`, so VAD never creates its incompatible internal
recorder. Remove the override and exact VAD pin when [upstream issue
#22](https://github.com/keyur2maru/vad/issues/22) ships Record 7 support. Keep
the Conduit-owned stream until upstream can also preserve externally managed
iOS audio sessions.

## Verify

```bash
flutter pub get
dart run build_runner build
flutter analyze
dart run tool/run_test_shards.dart
```

`flutter analyze` and the test suite are the local gates before handing work
off. `tool/run_test_shards.dart` runs every test file through a few combined
entrypoints, which is much faster than plain `flutter test`; use
`flutter test <file>` for a single file. CI (`.github/workflows/ci.yml`) is
skipped in this fork, so run both yourself; nothing runs them on your pull
request.

Tests use `flutter_test` with `package:checks` for assertions and `mocktail` for
mocks. Lints come from `flutter_lints` plus `riverpod_lint`.

## Release builds

```bash
# Android
flutter build apk --target-platform android-arm,android-arm64 --release
flutter build appbundle --target-platform android-arm,android-arm64 --release

# iOS
XCODE_XCCONFIG_FILE="$PWD/ios/Flutter/ArmOnly.xcconfig" flutter build ios --release
```

`scripts/release.sh` drives the upstream tagged release flow; its workflow
(`release.yml`), like `ci.yml`, is skipped in this fork.

## TestFlight (this fork)

Merging to `main` publishes nothing by itself: run `Scripts/testflight.sh subir`
on the signing Mac (`ssh mac`, MacBook Casa). It archives the app (`com.morenoibanez.chat`)
with its widget, share and screen share extensions, signs all four manually with the store
profiles from `Scripts/perfil-tienda.py`, uploads to App Store Connect, waits for
the build to be `VALID` and adds it to the internal testers group. The build
number is the UTC timestamp (`YYYYMMDDHHMMSS`); the version comes from
`pubspec.yaml`.

Casa already has Flutter, CocoaPods, Xcode, `~/Library/Keychains/build.keychain-db`
and `~/asc-certs/.kc-pass`. The App Store Connect key is read on the x86 host from
1Password (`k8s-pocharlies`, item "App Store Connect API — llm-status-ios CI") and
sent over ssh stdin, never as an argument or a file:

```bash
I=op://wfovwhcnq22jzbhaaupp24fb2y/2lq4bcvdv7yzmljrhknjz3ievy
{ printf 'export ASC_KEY_ID=%q ASC_ISSUER_ID=%q ASC_PRIVATE_KEY=%q\n' \
    "$(op-secret $I/key_id)" "$(op-secret $I/issuer_id)" "$(op-secret $I/private_key_p8)"
  cat <<'EOF'
main() {
  set -euo pipefail
  export PATH="/opt/homebrew/bin:$PATH" LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
  mkdir -p ~/builds && cd ~/builds
  [ -d conduit-testflight ] || git clone -q https://github.com/pocharlies-org/conduit conduit-testflight
  cd conduit-testflight && git fetch -q origin main && git checkout -qf --detach origin/main && git log -1 --oneline
  caffeinate -is bash Scripts/testflight.sh subir
}
main </dev/null; exit
EOF
} | ssh -o ServerAliveInterval=30 mac 'bash -s'
```

The run ends with `build <N> en el grupo de pruebas`. An `aviso:` line instead
means the upload went through but the group assignment has to be done in App
Store Connect. `ensayo` instead of `subir` archives and exports without uploading.

Each extension needs its App ID in the Apple developer portal with the app group
`group.com.morenoibanez.chat`; the script does not create App IDs.

`mac-build` cannot publish today (measured 2026-12-28): its `xcode-select` points
to the Command Line Tools and Dart native-asset hooks do not inherit
`DEVELOPER_DIR`, so the `objective_c` hook finds no iOS SDK. On a Mac with no
CocoaPods cache, `pod install` also fails because `download.onnxruntime.ai`
serves a certificate for another host name; Casa has both pods cached.

## Localization

Translations live in `lib/l10n/*.arb`, configured by `l10n.yaml`. English
(`app_en.arb`) is the template; every other locale mirrors its keys.

Do not hand-edit the generated localization Dart. Edit the ARB inputs and let
codegen regenerate. Two helpers validate the result, and CI runs the same
checks:

```bash
dart run tool/validate_arb_locales.dart
dart run tool/verify_arb_descriptions.dart
```

Every key in `app_en.arb` needs an `@key` entry with a `description`, and that
description is the only context a translator gets.

## Project layout

```text
lib/
  core/                 auth, routing, models, networking, database, platform services
    auth/               native cookie store access
    database/           Drift schema, DAOs, mappers, full-text search
    services/           API client, streaming, widgets, quick actions
  features/
    auth/               login and connection issues
    channels/           channel browsing and threaded messaging
    chat/               conversations, attachments, tools, streaming, voice call
    navigation/         chat shell, drawer, adaptive navigation
    notes/              note editor and AI-assisted note workflows
    notifications/      notification routing and gating
    profile/            theme, preferences, app customization
    prompts/            prompt helpers and prompt variable UI
    tools/              tool integration surfaces
    workspace/          native models, knowledge, prompts, tools, skills
  l10n/                 ARB translation sources
  shared/               reusable widgets, theme tokens, task infrastructure
```

## Conventions

- Diagnostics go through `DebugLogger` (`lib/core/utils/debug_logger.dart`) with
  slash-scoped `scope:` values like `auth/page`, `streaming/helper`, or
  `models/default`. No raw `print` calls.
- Credentials and auth tokens belong in `flutter_secure_storage` via
  `SecureCredentialStorage`. Auth-bearing headers stay scoped to Dio clients
  configured for the selected `ServerConfig.url`.
- `lib/core/services/api_service.dart` is roughly 6000 lines and mixes many
  endpoint families. Verify endpoint names against `openwebui-src/` before
  adding or changing API calls.
- Chat markdown is sanitized in `lib/features/chat/views/chat_page.dart`, but
  Chart.js blocks still render through a WebView in
  `lib/shared/widgets/markdown/markdown_config.dart`. Treat model output as
  untrusted when touching that pipeline.

## Platform permissions

**Android** requests microphone, camera, and optional location access for voice
input, image capture, and location sharing. Attachments go through the system
photo picker, so no broad storage permission is needed.

**iOS** requests microphone, speech recognition, camera, photo library, and
optional location-when-in-use access for the same workflows.

## Troubleshooting

| Symptom | Fix |
| --- | --- |
| `flutter pub get` cannot resolve `mermaid_core` | Submodules are missing. Run `git submodule update --init --recursive`. |
| Analyzer reports errors in files you never touched | Generated code is missing. Run `dart run build_runner build`. |
| Codegen fails with output conflicts | `dart run build_runner build --delete-conflicting-outputs` |
| iOS device build fails | `cd ios && pod install`, then confirm signing in Xcode. |
| Android build fails | Check the Java 17 / Gradle toolchain, then `flutter clean`. |
| Streaming stalls against your server | Confirm `ENABLE_WEBSOCKET_SUPPORT="true"` on the Open WebUI deployment. |
