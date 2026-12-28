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
- El servidor es Open WebUI 0.12.3 (`openwebui-src/`).

## Estados

`nativo` · `web embebida` (lo hace la web dentro de `lib/features/web_shell`, `Routes.web`) · `falta en la app` ·
`falta en el servidor` · `no procede`. P4 = DGX-2606, P5 = DGX-2607.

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
| Voz: cámara en la llamada | Vídeo en la conversación de voz, solo iOS y Android (VOZ; RN 18-12-2026) | web embebida | La web usa la cámara (`openwebui-src/src/lib/components/chat/MessageInput/CallOverlay.svelte`); en `Routes.web` no se ha probado. `voice_call/` y `voice_mode/` no usan cámara | **P5**: comprobar en el iPhone la llamada con cámara en `Routes.web`; si falla, arreglar el permiso en `web_shell_page.dart`. Nativo solo con un problema de uso escrito | Chat · entrada |
| Voz: compartir pantalla | Pantalla compartida en la voz, solo móvil (VOZ; RN 18-12-2026) | falta en la app | No hay ReplayKit en `ios/` | **P4**: Dani pidió clonar todo y no lo ha descartado (decisión de pm). Falta en la app y pide una extensión de emisión de iOS (ReplayKit) | Chat · entrada |
| Imágenes: crear y editar | Crear y editar desde el chat en todos los planes (IMG; RN 04-11-2026) | nativo | `lib/features/images/views/image_playground_page.dart`, `composer_overflow_items.dart` (`createImage`) | Se queda | Imágenes |
| Imágenes: plantillas, pincel, GIF, probador | Plantillas y boceto a imagen (RN 08-09-2026), probador virtual (RN 01-10-2026), GIF (RN 04-11-2026), pincel y comentarios fijados (IMG) | falta en el servidor | `openwebui-src/backend/open_webui/routers/images.py` solo ofrece generar y editar | No procede: son producto y modelos de OpenAI; editar con instrucción cubre el uso | Imágenes |
| Ficheros: adjuntar | Documentos, hojas, imágenes y audio en el chat (FIC; RN 06-10-2026) | nativo | `composer_overflow_items.dart` (`file`, `serverFile`, `photo`, `camera`, `web`) | Se queda | Chat · entrada |
| Ficheros: biblioteca | Biblioteca con carpetas y compartir (RN 07-08-2026, 09-09-2026); desde el 29-09-2026 «Space» la sustituye y trae Pages, documentos editables (RN 29-09-2026, 20-11-2026) | web embebida | Gestor de archivos en Controles de datos de la web; en la app, selector del servidor (`serverFile`) | Sin nativo: la web ya gestiona los ficheros (tanda T8 retirada). Para documentos editables están las notas (`lib/features/notes/`) | Ficheros |
| Ficheros: nubes externas | Google Drive, Box, Dropbox y SharePoint en la biblioteca (RN 13-08-2026, 10-09-2026) | falta en el servidor | `paridad-openwebui.md` lista Drive/OneDrive como opción de la web; su activación aquí no se comprobó | No procede: esos datos entran por conectores de Agent Gateway, no por una segunda biblioteca | Chat · entrada |
| Ficheros: entender vídeo | Vídeo y audio como entrada (RN 11-12-2026) | falta en el servidor | `routers/audio/__init__.py` transcribe audio; no hay ruta de vídeo | No procede: depende de un modelo de vídeo que el chat no tiene | — |
| Proyectos | Chats, ficheros e instrucciones por proyecto; compartibles (PRO) | nativo | `lib/features/navigation/views/folder_page.dart`, `widgets/folder_project_settings_sheet.dart` | Se queda: la carpeta es el proyecto | Carpetas |
| Proyectos: memoria propia | Memoria limitada al proyecto (PRO; RN 14-08-2026) | falta en el servidor | `routers/memories.py` es por usuario, sin ámbito de carpeta | No procede: exigiría modificar Open WebUI | Carpetas |
| Memoria | Recuerdos automáticos, resumen editable y borrado (MEM; RN 04-06-2026, 12-06-2026) | nativo | `lib/features/profile/views/personalization_page.dart`; herramientas `add_memory`/`search_memories` en `openwebui-src/backend/open_webui/tools/builtin.py` | Se queda. «Borrar todas» sigue siendo T13 de la paridad web | Ajustes · Personalización |
| Tareas | Tareas programadas con tope por plan (TAR) | nativo | `lib/features/automations/views/scheduled_tasks_page.dart` | Se queda | Automatizaciones |
| Tareas: por evento | Se disparan con Gmail, Slack o GitHub (RN 25-08-2026) | falta en el servidor | `routers/automations.py` no tiene disparadores ni webhooks | No procede: sería código propio en el servidor; los eventos de la casa van por Synapse | Automatizaciones |
| Tareas: asistente proactivo («dots») | Agente que trabaja entre conversaciones (RN 29-09-2026, 02-12-2026) | falta en el servidor | No hay router equivalente en `openwebui-src/backend/open_webui/routers/` | No procede: otro producto; los agentes de la casa viven en Orca | — |
| Búsqueda web | Búsqueda con fuentes, también sin sesión (chatgpt.com 28-12-2026; RN 30-11-2026) | nativo | `composer_overflow_items.dart` (`webSearch`), `streaming_status_widget.dart` | Se queda | Chat · entrada |
| Investigación a fondo | Plan editable, elección de sitios e informe exportable (DR; RN 10-02-2026) | falta en el servidor | Sin router ni herramienta; `retrieval/web/perplexity.py` solo nombra `sonar-deep-research` como modelo de búsqueda | **P5**, como historia aparte de `dgx-infra` (ver «Reparto de huecos»); sin pantalla nueva en la app | — |
| Lienzo | Retirado de los modelos actuales; texto y código van en bloques del chat (RN 28-05-2026). Los documentos editables pasan a Pages, dentro de Space (RN 29-09-2026) | web embebida | Bloques de código nativos en `packages/conduit_markdown`; previsualización en `openwebui-src/.../chat/Artifacts.svelte` | No procede nativo: ChatGPT lo retiró, los Artifacts ya están en la web (T15 retirada) y lo que hace Pages lo cubren en parte las notas | Chat · entrada |
| Modo agente | Retirado; lo sustituye «Work», con navegador en la nube (AG) | falta en el servidor | La app tiene herramientas, intérprete de código y terminales (`composer_overflow_items.dart`), sin navegador en la nube | No procede: el modo que se pedía clonar ya no existe y «Work» es otro producto | Conexiones e integraciones |
| Conectores: usar | Plugins que conectan apps, con varias cuentas por plugin (RN 17-09-2026) | nativo | `lib/features/integrations/`, `composer_overflow_items.dart` (herramientas) | Se queda; el duplicado lo trata P2 (DGX-2603) | Conexiones e integraciones |
| Conectores: autorizar (OAuth) | Se conectan cuentas desde la app, varias por plugin (RN 28-08-2026) | falta en la app | No hay estado «sin autorizar» en `packages/conduit_core/lib/models/tool.dart` | No procede en P4/P5: lo cubre P2 (DGX-2603), que abre la web para autorizar | Conexiones e integraciones |
| Modelos personalizados | GPTs retirados el 11-12-2026 y migrados a skills y plugins (GPT) | nativo | `lib/features/workspace/views/models/`, `skills/` | Se queda: ya hay modelos y skills propios | Espacio de trabajo |
| Compartir: enlace | Enlace a un chat, actualizable (SH; RN 18-06-2026) | nativo | `lib/features/chat/widgets/chat_share_sheet.dart` | Se queda | Chat · menú |
| Compartir: abrir un enlace | El enlace compartido se abre y se continúa (SH, consultada 28-12-2026) | web embebida | La web sirve `/s/{id}`; la búsqueda devuelve instantáneas que la app no abre (`global_search_page.dart:124`) | **P5**: `Routes.web` recibe el `shareId` (nunca una URL: el web shell lleva la cookie de sesión), `WebShellPage` carga `buildChatShareUri` y esa rama de la búsqueda lo usa; sin visor nativo. Abrir enlaces desde fuera de la app queda fuera | Compartido |
| Compartir: hacia la app | Aparece en la hoja de compartir de iOS (sin fuente oficial de OpenAI; [guía de terceros](https://chatgptmobile.com/chatgpt-app-iphone/), consultada 28-12-2026) | nativo | `ios/ShareExtension/ShareViewController.swift`, `android/app/src/main/AndroidManifest.xml` (`SEND`) | Se queda | — |
| Grupos | Ya no se pueden crear ni unirse desde el 09-07-2026 (GRP) | nativo | `lib/features/channels/views/channel_page.dart` | Se queda: los canales superan lo que ofrece ChatGPT | Canales |
| Widgets: pantalla de inicio | Widget con mensaje, cámara, foto, voz y micrófono (RN 21-02-2025) | nativo | `ios/ConduitWidget/ConduitWidget.swift` (`systemMedium`) | Se queda | — |
| Widgets: pantalla bloqueada y Dynamic Island | Voz en directo en pantalla bloqueada e isla (RN 31-08-2026) | nativo | La llamada de voz se registra como llamada del sistema, con colgar y silenciar (`callkit_service.dart`, `_startCallKit` en `chat_voice_mode_controller.dart`); no visto en un dispositivo. El widget solo declara `.systemMedium` | No procede una actividad en directo: duplicaría el control de CallKit. El acceso rápido desde la pantalla bloqueada no lo cita la fuente y no tiene un problema de uso que lo justifique: Siri, los accesos del icono y el widget de inicio ya abren la voz | — |
| Widgets: Apple Watch | App de reloj con atajos en la esfera (RN 17-12-2026) | falta en la app | No hay destino watchOS en `ios/` | **P5**: Dani pidió clonar todo y no lo ha descartado (decisión de pm). Pide un destino watchOS, que hoy no existe | — |
| Atajos: Siri y accesos del icono | Acción de voz desde Atajos ([foro de OpenAI](https://community.openai.com/t/option-to-open-chatgpt-ios-app-in-voice-mode/831779), no oficial, consultado 28-12-2026) | nativo | `ios/Runner/ConduitAppIntents.swift`, `lib/platform/quick_actions_service.dart` | Se queda | — |
| Atajos: Centro de control y botón de acción | Sin confirmar: ni las notas de versión ni la ayuda de OpenAI consultadas el 28-12-2026 documentan un control propio; solo [terceros](https://techverdict.co/10-chatgpt-tricks-for-your-iphone-and/) | falta en la app | Sin `ControlWidget` en `ios/` | No procede: no está confirmado que ChatGPT lo tenga; Siri y los accesos del icono ya cubren el arranque rápido | — |
| Atajos: teclado | Atajos en la web (RN 13-02-2026, 27-02-2026) | web embebida | La web trae atajos reasignables; en la app, envío con teclado (`modern_chat_input.dart`) y, en Mac, Cmd+N, Cmd+K, Cmd+1 a 5, Cmd+coma y Esc (`drawer_shell_page.dart`, `isIOSAppOnMac`) | No procede añadir nativo: el uso principal es el teléfono, Mac ya tiene los básicos y la web el resto | Ajustes · Atajos |

## Reparto de huecos

- **P4 (DGX-2606)**: compartir pantalla en la conversación de voz.
- **P5 (DGX-2607)**:
  - App de Apple Watch.
  - Cámara en la llamada: probarla en el iPhone a través del web shell. El simulador no la valida (riesgo residual).
  - Enlaces compartidos: tocar una instantánea en la búsqueda abre `/s/{id}` en el web shell, con test de widget.
  - Investigación a fondo: historia aparte en `dgx-infra`. Antes hay que decidir si es herramienta
    (`dgx-infra/k8s/apps/chat/tools/`) o modelo, qué modelo, qué buscador y con qué salida de red (el chat no tiene
    salida WAN), el formato del informe con fuentes y el tiempo máximo. No le aplican los criterios de Flutter ni ARB.
- **P2 (DGX-2603)**: autorizar conectores OAuth.
- **No procede**: el resto de `falta …`, con su motivo en la fila.
