# openChat frente a ChatGPT (DGX-2602)

Consultado el **28-12-2026**. Complementa a [`paridad-openwebui.md`](paridad-openwebui.md), que tiene el inventario de la
web y de la app: aquí no se repite, se enlaza (columna «Fila OW», zonas de sus tablas «La superficie de la web» y
«Estado en la app»).

## Cómo se miró y qué no

- ChatGPT: centro de ayuda y notas de versión de OpenAI, y chatgpt.com **sin sesión** (menú «+»: fotos y búsqueda web;
  crear imagen, investigación a fondo y ficheros piden sesión).
- **No se vio chatgpt.com con cuenta**: la cuenta guardada responde `account_deactivated`.
- **No se vio la app de ChatGPT**: el simulador iOS no tiene App Store ni TestFlight y no hay emulador Android.
- openChat: se leyó el código de este repo (rama desde `9e4a400f`). La evidencia es la ruta; no se recorrió en pantalla.
- El servidor desplegado es Open WebUI **v0.14.3** (`ARG OPEN_WEBUI_VERSION` de `dgx-infra/k8s/apps/chat/Dockerfile`).
  Las rutas `backend/…` y `src/…` de la matriz son de la fuente de ese tag, no de `openwebui-src/`, que va por detrás.
  El inventario de `paridad-openwebui.md` es anterior a esa versión. Lo que está en la fuente no se probó en el servidor
  vivo: por eso esas filas van a verificar.

## Estados

`nativo` · `web embebida` (lo hace la web dentro de `lib/features/web_shell`, `Routes.web`) · `falta en la app` ·
`falta en el servidor` · `no procede`. «Verificar» = la fuente lo trae y falta activarlo o probarlo. P4 = DGX-2606, P5 = DGX-2607.

## Fuentes

| Ref | Fuente |
|---|---|
| RN | [Notas de versión de ChatGPT](https://help.openai.com/en/articles/6825453-chatgpt-release-notes); la fecha de cada fila es la de la entrada |
| VOZ | [ChatGPT Voice](https://help.openai.com/en/articles/20001274-chatgpt-voice) |
| IMG | [Images in ChatGPT](https://help.openai.com/en/articles/11084440-images-in-chatgpt) |
| FIC | [File uploads FAQ](https://help.openai.com/en/articles/8555545-file-uploads-faq) |
| PRO | [Projects in ChatGPT](https://help.openai.com/en/articles/10169521-projects-in-chatgpt) |
| MEM | [Memory FAQ](https://help.openai.com/en/articles/8590148-memory-faq) |
| TAR | [Scheduled tasks](https://help.openai.com/en/articles/10291617-scheduled-tasks-in-chatgpt) |
| DR | [Deep research](https://help.openai.com/en/articles/10500283-deep-research-in-chatgpt) |
| AG | [Agentic tools](https://help.openai.com/en/articles/20001275-agentic-tools-in-chatgpt) |
| GPT | [Custom GPT retirement FAQ](https://help.openai.com/en/articles/20001519-custom-gpt-retirement-and-migration-faq) |
| SH | [Shared links](https://help.openai.com/en/articles/7925741-chatgpt-shared-links-faq) |
| GRP | [Retiring group chats](https://help.openai.com/en/articles/12703475-group-chats-in-chatgpt) |
| MOV | [Nueva experiencia de la app móvil](https://help.openai.com/en/articles/20001723-using-the-new-experience-in-the-chatgpt-mobile-app) |

## Matriz

| Área | Qué hace ChatGPT (fuente y fecha) | openChat | Evidencia | Decisión y porqué | Fila OW |
|---|---|---|---|---|---|
| Voz: conversación | Voz en vivo, modelo Live 1.2 (VOZ; RN 18-12-2026) | nativo | `lib/features/chat/voice_call/`, `lib/features/chat/voice_mode/` | Se queda; la calidad depende de los modelos de voz de la casa | Chat · entrada |
| Voz: dictado y leer en voz alta | Dictado con texto en vivo (VOZ; RN 18-11-2026) y voces de lectura (RN 15-12-2026) | nativo | `lib/features/chat/services/voice_input_service.dart`, `text_to_speech_service.dart`, `ios/Runner/NativeSttBridge.swift` | Se queda | Ajustes · Audio |
| Voz: cámara en la llamada | Vídeo en la conversación de voz, solo iOS y Android (VOZ; RN 18-12-2026) | web embebida | La web usa la cámara (`src/lib/components/chat/MessageInput/CallOverlay.svelte`); el shell concede cámara y micrófono solo a la instancia (DGX-2607); falta probarlo en iPhone. `voice_call/` y `voice_mode/` no usan cámara | **P5**: comprobar en el iPhone la llamada con cámara en `Routes.web`; si falla, arreglar el permiso en `web_shell_page.dart`. Nativo solo con un problema de uso escrito | Chat · entrada |
| Voz: compartir pantalla | Pantalla compartida en la voz, solo móvil (VOZ; RN 18-12-2026) | nativo | `ios/ScreenShareExtension` (ReplayKit) y `ScreenCaptureService.kt` (MediaProjection), puerto `ScreenCapturePort` (DGX-2606); cada turno lleva un fotograma. La voz en tiempo real no ve la pantalla: solo lo que delega al modelo de chat | **P4**: Dani pidió clonar todo y no lo ha descartado (decisión de pm). Hecho; verla en el iPhone queda como riesgo residual (el simulador no emite pantalla) | Chat · entrada |
| Imágenes: crear y editar | Crear y editar desde el chat en todos los planes (IMG; RN 04-11-2026) | nativo | `lib/features/images/views/image_playground_page.dart`, `composer_overflow_items.dart` (`createImage`) | Se queda | Imágenes |
| Imágenes: pincel y marcado | Pincel y comentarios fijados sobre la imagen (IMG) | web embebida | «Edit area» y «Markup» en `src/lib/components/common/ImagePreview.svelte` (CHANGELOG 0.14.1); piden un modelo de edición | **P5**, verificar: que el motor de imagen del chat acepta la máscara | Imágenes |
| Imágenes: plantillas, GIF, probador | Plantillas y boceto a imagen (RN 08-09-2026), probador virtual (RN 01-10-2026), GIF (RN 04-11-2026) | falta en el servidor | `backend/open_webui/routers/images.py` solo ofrece `/generations` y `/edit`; no hay plantillas, GIF ni probador | **P5**, decisión de pm: plantillas con Prompts y `studio_image`, probador con `studio_image` (sin confirmar), GIF por la cola de `/chat-studio` | Imágenes |
| Ficheros: adjuntar | Documentos, hojas, imágenes y audio en el chat (FIC; RN 06-10-2026) | nativo | `composer_overflow_items.dart` (`file`, `serverFile`, `photo`, `camera`, `web`) | Se queda | Chat · entrada |
| Ficheros: biblioteca | Biblioteca con carpetas y compartir (RN 07-08-2026, 09-09-2026); desde el 29-09-2026 «Space» la sustituye y trae Pages, documentos editables (RN 29-09-2026, 20-11-2026) | web embebida | Gestor de archivos en Controles de datos de la web; en la app, selector del servidor (`serverFile`) | Sin nativo: la web ya gestiona los ficheros (tanda T8 retirada). Para documentos editables están las notas (`lib/features/notes/`) | Ficheros |
| Ficheros: nubes externas | Google Drive, Box, Dropbox y SharePoint en la biblioteca (RN 13-08-2026, 10-09-2026) | falta en el servidor | `backend/open_webui/config.py` trae Drive, OneDrive y SharePoint apagados por defecto, y `dgx-infra/k8s/apps/chat/deployment.yaml` no los enciende; Box y Dropbox no tienen integración | **P5**, decisión de pm: encender Drive, OneDrive y SharePoint (variables y app OAuth). Box y Dropbox no tienen integración y no se construye: quedan `no validado`. En la app, el selector del sistema ya enseña los proveedores de Ficheros (verificar) | Chat · entrada |
| Ficheros: entender vídeo | Vídeo y audio como entrada (RN 11-12-2026) | web embebida | Capacidad de modelo «Video Input» (`src/lib/components/workspace/Models/Capabilities.svelte`, CHANGELOG 0.14.1) | **P5**, verificar: activarla en un modelo de LiteLLM que acepte vídeo | — |
| Proyectos | Chats, ficheros e instrucciones por proyecto; compartibles (PRO) | nativo | `lib/features/navigation/views/folder_page.dart`, `widgets/folder_project_settings_sheet.dart` | Se queda: la carpeta es el proyecto | Carpetas |
| Proyectos: memoria propia | Memoria limitada al proyecto (PRO; RN 14-08-2026) | web embebida | `backend/open_webui/models/memories.py` tiene `folder_id`; opción «Folder only» (CHANGELOG 0.14.1) | **P5**, verificar: que un recuerdo de una carpeta no sale de ella, también desde openChat. En carpetas compartidas lo ven sus miembros | Carpetas |
| Memoria | Recuerdos automáticos, resumen editable y borrado (MEM; RN 04-06-2026, 12-06-2026) | nativo | `lib/features/profile/views/personalization_page.dart`; herramientas `add_memory`/`search_memories` en `backend/open_webui/tools/builtin.py` | Se queda. «Borrar todas» sigue siendo T13 de la paridad web | Ajustes · Personalización |
| Tareas | Tareas programadas con tope por plan (TAR) | nativo | `lib/features/automations/views/scheduled_tasks_page.dart` | Se queda | Automatizaciones |
| Tareas: por evento | Se disparan con Gmail, Slack o GitHub (RN 25-08-2026) | falta en el servidor | `backend/open_webui/routers/automations.py` tiene `GET\|POST /hooks/{id}/{token}` (CHANGELOG 0.14.0); nada le envía los eventos de Gmail, GitHub o Slack | **P5**, decisión de pm: verificar el webhook y añadir en `synapse` el adaptador que le envíe los eventos; Slack pide además su ruta en el gateway | Automatizaciones |
| Tareas: asistente proactivo («dots») | Agente que trabaja entre conversaciones (RN 29-09-2026, 02-12-2026) | falta en el servidor | Hay automatizaciones programadas, por webhook y en Python (`backend/open_webui/routers/automations.py`, CHANGELOG 0.14.0 y 0.14.1); no un agente que trabaje entre conversaciones | **P5**, decisión de pm: probar primero con esas automatizaciones y construir solo lo que falte | — |
| Búsqueda web | Búsqueda con fuentes, también sin sesión (chatgpt.com 28-12-2026; RN 30-11-2026) | nativo | `composer_overflow_items.dart` (`webSearch`), `streaming_status_widget.dart` | Se queda | Chat · entrada |
| Investigación a fondo | Plan editable, elección de sitios e informe exportable (DR; RN 10-02-2026) | falta en el servidor | Sin modo ni modelo de investigación. El modo nativo ya tiene `search_web` y `fetch_url` (`backend/open_webui/tools/builtin.py`) | **P5**, historia aparte: un modelo «Investigación» con búsqueda web e instrucciones de informe (cinco fuentes enlazadas como mínimo); sin código ni pantalla nueva | — |
| Lienzo | El lienzo se retiró de los modelos actuales; texto y código van en bloques del chat (RN 28-05-2026) | no procede | Bloques de código nativos en `packages/conduit_markdown`; previsualización y artefactos guardados en `src/lib/components/chat/Preview.svelte` y `backend/open_webui/routers/artifacts.py` | Retirado por ChatGPT: nada que clonar. Los Artifacts siguen en la web; los documentos editables son la fila de Pages | Chat · entrada |
| Lienzo: Pages | Documentos editables dentro de Space, escritos con ChatGPT (RN 29-09-2026, 20-11-2026) | web embebida | Notas con páginas e historial: `backend/open_webui/models/notes.py` (`data.pages`, `note_history`). La app escribe `data` (`api_service_notes.dart`) | **P5**, verificar: que editar desde openChat una nota de dos páginas no pierde ninguna; si falla, se arregla en el modelo de nota de `conduit_core` | Notas |
| Modo agente | El modo agente está retirado (AG) | no procede | AG: «agent mode is no longer available» | Retirado por ChatGPT: nada que clonar. Su sustituto es la fila de Work | Conexiones e integraciones |
| Modo agente: Work | Tareas que ejecuta ChatGPT con un navegador en la nube (AG, consultada 28-12-2026) | falta en el servidor | `backend/open_webui/routers/machines.py` da terminal y navegador de una máquina conectada (Open Terminal), que no está desplegada; la app tiene herramientas, intérprete de código y terminales | **P5**, decisión de pm: comparar antes de construir (máquina conectada, `/playwright`, `agent-browser-server`) | Conexiones e integraciones |
| Conectores: usar | Plugins que conectan apps, con varias cuentas por plugin (RN 17-09-2026) | nativo | `lib/features/integrations/`, `composer_overflow_items.dart` (herramientas) | Se queda; el duplicado lo trata P2 (DGX-2603) | Conexiones e integraciones |
| Conectores: autorizar (OAuth) | Se conectan cuentas desde la app, varias por plugin (RN 28-08-2026) | falta en la app | No hay estado «sin autorizar» en `packages/conduit_core/lib/models/tool.dart` | No procede en P4/P5: lo cubre P2 (DGX-2603), que abre la web para autorizar | Conexiones e integraciones |
| Modelos personalizados | GPTs retirados el 11-12-2026 y migrados a skills y plugins (GPT) | nativo | `lib/features/workspace/views/models/`, `skills/` | Se queda: ya hay modelos y skills propios | Espacio de trabajo |
| Compartir: enlace | Enlace a un chat, actualizable (SH; RN 18-06-2026) | nativo | `lib/features/chat/widgets/chat_share_sheet.dart` | Se queda | Chat · menú |
| Compartir: abrir un enlace | El enlace compartido se abre y se continúa (SH, consultada 28-12-2026) | web embebida | La web sirve `/s/{id}`; la app lo abre en `Routes.web` desde la búsqueda y desde un enlace en una respuesta (DGX-2607) | **P5**: `Routes.web` recibe el `shareId` (nunca una URL: el web shell lleva la cookie de sesión), `WebShellPage` carga `buildChatShareUri` y esa rama de la búsqueda lo usa; sin visor nativo. Abrir enlaces desde fuera de la app queda fuera | Compartido |
| Compartir: hacia la app | Aparece en la hoja de compartir de iOS (sin fuente oficial de OpenAI; [guía de terceros](https://chatgptmobile.com/chatgpt-app-iphone/), consultada 28-12-2026) | nativo | `ios/ShareExtension/ShareViewController.swift`, `android/app/src/main/AndroidManifest.xml` (`SEND`) | Se queda | — |
| Grupos | Ya no se pueden crear ni unirse desde el 09-07-2026 (GRP) | nativo | `lib/features/channels/views/channel_page.dart` | Se queda: los canales superan lo que ofrece ChatGPT | Canales |
| Widgets: pantalla de inicio | Widget con mensaje, cámara, foto, voz y micrófono (RN 21-02-2025) | nativo | `ios/ConduitWidget/ConduitWidget.swift` (`systemMedium`) | Se queda | — |
| Widgets: pantalla bloqueada y Dynamic Island | Voz en directo en pantalla bloqueada e isla (RN 31-08-2026) | nativo | La llamada de voz se registra como llamada del sistema, con colgar y silenciar (`callkit_service.dart`, `_startCallKit` en `chat_voice_mode_controller.dart`); no visto en un dispositivo. El widget solo declara `.systemMedium` | No procede una actividad en directo: la cubre la llamada CallKit y no se pierde función. Sin ver en un dispositivo: qa lo comprueba en P5 y, si no aparece, vuelve | — |
| Widgets: Apple Watch | App de reloj con atajos en la esfera (RN 17-12-2026) | falta en la app | No hay destino watchOS en `ios/` | **P5**: Dani pidió clonar todo y no lo ha descartado (decisión de pm). Pide un destino watchOS, que hoy no existe | — |
| Atajos: Siri y accesos del icono | Acción de voz desde Atajos ([foro de OpenAI](https://community.openai.com/t/option-to-open-chatgpt-ios-app-in-voice-mode/831779), no oficial, consultado 28-12-2026) | nativo | `ios/Runner/ConduitAppIntents.swift`, `lib/platform/quick_actions_service.dart` | Se queda | — |
| Atajos: Centro de control y botón de acción | Control «Open ChatGPT Voice» para el botón de acción ([MacRumors](https://www.macrumors.com/how-to/chatgpt-iphone-action-button-assistant/), 23-12-2025) y el Centro de control ([guía de Techish](https://jjtechish.substack.com/p/how-to-use-chatgpt-voice), consultada 28-12-2026). Terceros: no está en notas oficiales de OpenAI | nativo | `ios/ConduitWidget/ConduitVoiceControl.swift` (iOS 18, DGX-2607) | **P5**, decisión de pm: control propio de voz (`ControlWidget`) sobre los App Intents que ya existen | — |
| Atajos: teclado | Atajos en la web (RN 13-02-2026, 27-02-2026) | web embebida | La web trae atajos reasignables; en la app, envío con teclado (`modern_chat_input.dart`) y, en Mac, Cmd+N, Cmd+K, Cmd+1 a 5, Cmd+coma y Esc (`drawer_shell_page.dart`, `isIOSAppOnMac`) | No procede añadir nativo: el uso principal es el teléfono, Mac ya tiene los básicos y la web el resto | Ajustes · Atajos |

## Reparto de huecos

- **P4 (DGX-2606)**: compartir pantalla en la conversación de voz.
- **P5 (DGX-2607)**:
  - En la app: Apple Watch y control de voz para el Centro de control y el botón de acción.
  - Cámara en la llamada: probarla en el iPhone a través del web shell. El simulador no la valida (riesgo residual).
  - Enlaces compartidos: tocar una instantánea en la búsqueda abre `/s/{id}` en el web shell, con test de widget.
  - Comprobación de qa: que la llamada CallKit se ve en pantalla bloqueada y Dynamic Island.
  - Verificar lo que v0.14.3 ya trae: pincel y marcado, vídeo como entrada, memoria por carpeta, páginas en notas y
    webhook de automatizaciones.
  - Historias aparte (no les aplican los criterios de Flutter ni ARB):
    - Investigación a fondo: modelo con búsqueda web; el tiempo máximo se mide.
    - Plantillas, GIF y probador de imágenes.
    - Drive, OneDrive y SharePoint; Box y Dropbox quedan `no validado`.
    - Eventos de Gmail, GitHub y Slack hacia el webhook.
    - Asistente proactivo (dots).
    - Work con navegador en la nube.
- **P2 (DGX-2603)**: autorizar conectores OAuth.
- **Retirado por ChatGPT**: el lienzo y el modo agente como tales.
- **Fuera porque no se pierde función**: actividad en directo (CallKit) y atajos de teclado (web y Mac).
