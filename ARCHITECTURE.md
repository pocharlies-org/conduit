# conduit (openChat)

## Producto y clientes
Chat de la casa sobre Open WebUI (chat.e-dani.com). Clientes: web Open WebUI (Svelte, `dgx-infra/k8s/apps/chat`),
este repo (Flutter, iOS/iPad y Android; bundle `com.morenoibanez.chat`; Apple Watch en SwiftUI, watchOS 10), `openwebui-ios` (SwiftUI, sin uso).
Base compartida: API del servidor (`/api/v1/*`, `tool_server.connections`). Se comparte el criterio, no el código.

## Dependencias
- Consume: REST, SSE y socket.io de Open WebUI (versión: `ARG OPEN_WEBUI_VERSION` de `dgx-infra/k8s/apps/chat/Dockerfile`,
  se actualiza sola; `openwebui-src/` puede ir por detrás y no sirve para saber qué tiene el servidor); OIDC PKCE
  (OWU-134; el canje de token solo admite usuarios del grupo `/edani-users`); ruta bearer `/api/*` (`dgx-infra`
  `ingressroute.yaml`, OWU-95). También admite servidores OpenAI compatibles, Ollama y Hermes. El canje responde
  400 tanto a un token que no admite como a un fallo de Open WebUI contra Keycloak: la app pide elegir cuenta, pero no
  borra el refresh token. Desde 0.14 las «tasks» son «runs»: parar una sola respuesta (`/api/v1/runs/{id}/cancel`) es
  solo de administrador; parar el chat entero, de cualquiera.
- Upstream `cogwheel0/conduit` (fork). Submódulos en `third_party/`; `openwebui-src/` solo como referencia.
- Dependen de él: `dgx-infra/k8s/apps/chat/aasa.yaml` (equipo y bundle: cambian a la vez).

## Stack
Flutter >=3.47, Dart >=3.13, pub workspace (`conduit_core`, `conduit_markdown`, `conduit_theme`, `conduit_home`),
Riverpod 3.4 con codegen, go_router 18, dio 5, drift, freezed, pigeon (`pigeons/`), material_ui y cupertino_ui.

## Componentes compartidos
- Filas del compositor: `lib/features/chat/widgets/composer_overflow_items.dart` (menú Material y panel iOS).
- Herramientas del servidor: `ToolsList` y `Tool` en `conduit_core`. Las conexiones y su permiso los define el servidor.
- Conexiones personales: `conduit_core/lib/features/integrations`, `lib/features/integrations`.
- Lo que la app no tiene nativo: `WebShellPage` (`Routes.web`, OWU-144). Recibe como mucho un id (`note` o
  `share`), nunca una URL; concede cámara y micrófono solo al origen de la instancia.
  La web lleva su propia sesión: la app no le entrega el token nativo (DGX-2624). En chat.e-dani.com entra por la
  SSO del borde (oauth2-proxy-chat + trusted-header), que el WebView conserva; el login PKCE de la app usa el
  navegador del sistema y no la comparte, así que la web pide login la primera vez.
  La sesión de la web es de la cuenta que la abrió (`PreferenceKeys.webShellSessionOwner`); `WebShellPage` vacía el
  WebView antes de cargar para cualquier otra. `_enterAccountBoundary` y `_logoutInternal` lo purgan además al salir
  (DGX-2627). Una página abierta desde la barra lateral la cierra antes
  (`closeSidebarDrawerIfOverlay`), o queda por debajo.
- `ios/Runner/StartVoiceCallIntent.swift` se compila en Runner y en `ConduitWidgetExtension` (control de iOS 18).
- Notas: desde Open WebUI 0.14 el servidor guarda `data.pages` y rechaza un guardado que las incluya. Las actualizaciones
  pasan por `noteUpdateBody`, y las altas que reenvían `data` guardada, por `noteCreateData`
  (`conduit_core/lib/models/note.dart`); una nota de varias páginas es de solo lectura en la app y se edita en la web
  (DGX-2613).
- Adjuntos de nota: son enlaces `[nombre](/api/v1/files/{id}/content)` dentro de `content.md`, no `data.files` (0.14 lo
  rechaza). `Note.attachments` une esos enlaces con los `files` que aún guarde un servidor anterior; adjuntar y quitar
  reescriben el texto, también el que el editor tiene abierto (`note_attachment_links.dart`, DGX-2626).

- Apple Watch (`ios/ConduitWatch`, SwiftUI, sin Flutter; DGX-2615): el iPhone le pasa por
  `updateApplicationContext` solo URL, cuenta, JWT de acceso y modelo (`watchLinkContext` en `conduit_core`,
  `ios/Runner/WatchLinkBridge.swift`). Ni refresh token ni API key; con cabeceras propias, mTLS, certificado
  autofirmado o `http` no viaja credencial. Ampliar lo que viaja pide dictamen de security.

## Cómo se construye
Lógica sin UI en `conduit_core` (Riverpod sin Flutter); UI en `lib/features/<área>`; textos en todos los `lib/l10n/app_*.arb`.

## Tests
`git submodule update --init --recursive --depth 1 third_party/katex third_party/mermaid`, `flutter pub get`,
`dart run build_runner build` (raíz y paquetes), `flutter analyze --no-fatal-warnings --no-fatal-infos`,
`dart run tool/run_test_shards.dart`, `dart test` y `dart analyze --fatal-infos` en core, markdown y theme,
`dart tool/platform_ui_lint.dart --base-ref origin/main`, `dart run tool/check_package_boundaries.dart`,
`dart run tool/verify_arb_descriptions.dart`, `dart run tool/validate_arb_locales.dart`.

## CI, entrega y trampas
Tronco `main`; no se despliega en el clúster. `ci.yml` y `release.yml` están saltados en el fork (INFRA-1218):
la evidencia se pega en la PR. No hay publicación automática a TestFlight. En iOS y Android
`socket_io_client` solo habla WebSocket (no hay reserva a polling): el servidor necesita `ENABLE_WEBSOCKET_SUPPORT=true` y
la ruta bearer `/ws/socket.io` (`dgx-infra` y `k8s-infra-pocharlies`); sin socket no hay `session_id` ni herramientas nativas. Cada divergencia encarece traer upstream.
