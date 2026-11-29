# Protocolo de comunicación

Estado a 2026-11-28 (commit `89e3833` + cambios de la Fase 0, ver [CHANGELOG.md](CHANGELOG.md)). Si cambias un mensaje, actualiza esta tabla en el mismo commit.

Columnas **¿Se maneja?**: ✅ sí · ⚠️ sí, pero con problema · ❌ el otro lado lo ignora · 🕸️ código muerto o legado.

## 1. Descubrimiento (UDP)

| Dirección | Puerto | Contenido | Notas |
|---|---|---|---|
| Teléfono → broadcast `255.255.255.255` | 47777 | Texto plano `DISCOVER_PLAYAUDIO_REQUEST` (3 envíos cada 500 ms) | `lib/services/discovery_service.dart` |
| PC → teléfono (unicast al puerto de origen) | origen | `{"type":"DISCOVER_RESPONSE","hostname","ip","port":47778}` | ⚠️ `ip` sale de una heurística (`getLocalIP`, `src/main/index.js:110`) y puede ser la de una VPN o Hyper-V. Mejor usar la IP de origen del paquete (BUG-29). |

Escaneo: 5 s. Tras ese tiempo el teléfono cierra el socket.

## 2. WebSocket `ws://<ip-pc>:47778` (JSON)

### 2.1 Teléfono → PC

Desde la Fase 0, la PC **ignora cualquier comando que no sea `PAIR_REQUEST` mientras el socket no esté emparejado**. Por eso lo que el teléfono pide antes de ser aceptado (`GET_QUEUE_AND_SUGGESTIONS`, `GET_CURRENT_STATE`, ajustes) se descarta, y la PC envía ese estado por su cuenta al aceptar (ver `PAIR_ACCEPTED` en 2.2).

| type | Campos | ¿Se maneja? | Notas |
|---|---|---|---|
| `PAIR_REQUEST` | `deviceId` (persistente), `deviceName` (modelo) | ✅ | Desde la Fase 2: uno por conexión; la PC confía por `deviceId`. Antes: | Se envía **dos veces** por conexión con nombres distintos. La PC ignora el segundo si el socket ya está emparejado o ya tiene una solicitud pendiente. La confianza se sigue decidiendo por nombre (BUG-10). |
| `GET_CURRENT_STATE` | — | ✅ | La PC pide al renderer un `MUSIC_PROGRESS` inmediato. |
| `GET_QUEUE_AND_SUGGESTIONS` | — | ✅ | Responde `QUEUE_AND_SUGGESTIONS_UPDATE` solo a ese cliente. |
| `GET_QUEUE` | — | 🕸️ | Responde `RESTORE_QUEUE`. El teléfono ya no lo usa. |
| `SET_VOLUME` | `value` (int 0–100) | ✅ | Cambia el **volumen maestro de Windows** (`loudness`). Solo con el socket emparejado. |
| `TOGGLE_MUTE` | — | ✅ | Silencia Windows. Solo con el socket emparejado. |
| `SET_MUSIC_VOLUME` | `value` | ✅ | Volumen del reproductor de la PC. |
| `MUSIC_PLAY` | `url` (opcional `#t=N`) | ⚠️ | Se usa también para **reanudar**. Si no trae `#t`, la PC añade `#t=Date.now()` y salta al final (BUG-08). |
| `MUSIC_PAUSE` | — | ✅ | |
| `MUSIC_SEEK` | `value` (segundos) | ✅ | |
| `PLAY_TRACK_FROM_REMOTE` | `track` | ✅ | Lo agrega a la cola si no está, lo reproduce y genera sugeridas. El teléfono también lo usa para emular siguiente/anterior. |
| `PLAY_PLAYLIST_FROM_REMOTE` | `tracks[]` | ✅ | Reemplaza la cola. |
| `ADD_TO_QUEUE` | `track` o `tracks[]` | ✅ | Ignora duplicados por `videoId`. |
| `REMOVE_FROM_QUEUE` | `index` | ✅ | |
| `REORDER_QUEUE` | `oldIndex`, `newIndex` | ⚠️ | El teléfono manda los índices de `ReorderableListView` sin ajustar y la PC no resta 1: al arrastrar hacia abajo queda una posición desfasado (BUG-37). |
| `PC_LIMPIAR_COLA` | — | ✅ | |
| `TOGGLE_AUTOPLAY_SUGERIDAS` | — | ⚠️ | No se guarda en disco (BUG-24). |
| `RELOAD_SUGGESTIONS` | — | ✅ | |
| `SYNC_QUEUE` | `queue[]` | ⚠️ | Reemplaza la cola de la PC y no avisa a nadie. Solo lo envía `addPlaylistToQueue` en modo remoto (BUG-18). `duration` como `Duration` rompe el JSON (BUG-13). |
| `SYNC_SUGGESTIONS` | `suggestions[]` | 🕸️ | La PC solo lo usa si no tiene sugeridas. |
| `SYNC_SETTINGS` | `repeatMode` (`none`/`all`/`single`), `autoplay` | ✅ | Fase 2: el teléfono ya envía `none`/`all` y la PC normaliza los valores viejos; ya no se envía al conectar. Antes: | La PC espera `none`/`all`/`single` (BUG-11). Se envía al conectar y pisa el valor de la PC (BUG-12). |
| `SYNC_PLAYBACK_SETTINGS` | `audioQuality`, `skipSilence`, `mixMode`, `mixTransitionDuration`, `equalizerBands[10]` | ⚠️ | Se envía al conectar (BUG-12). EQ y calidad no tienen efecto (BUG-21). |
| `MUSIC_NEXT` / `MUSIC_PREVIOUS` | — | ✅ | Fase 2 (MEJ-22): la PC decide la siguiente/anterior (cola, repetición, sugeridas). |
| `MUSIC_RESUME` | — | ✅ | Fase 2: reanuda sin recargar (reemplaza a `MUSIC_PLAY` + `#t=`). |
| `TRANSFER_SESSION` | `tracks[]` (desde la canción actual), `position` (segundos) | ✅ | Fase 3 (FEAT-01): el teléfono pasa su música a la PC. La PC reemplaza la cola y empieza la primera en `position`, sin crossfade (`MUSIC_PLAY` con `#t=` al renderer). El teléfono lo envía después de `PAIR_ACCEPTED` y deja de sonar. Para el sentido contrario no hay mensaje nuevo: el teléfono envía `MUSIC_PAUSE`, se desconecta y sigue en local desde la última posición de `MUSIC_PROGRESS`. |
| `DISCONNECT_CLIENT` | — | ✅ | La PC cierra el socket. |

### 2.2 PC → teléfono

Los mensajes de difusión (`broadcast`) solo llegan a sockets emparejados.

| type | Campos | ¿Se maneja? | Notas |
|---|---|---|---|
| `STATE_CHANGED` | `volume`, `muted` | ✅ | Al emparejar y cada vez que cambia el volumen de Windows (sondeo de 1 s, solo mientras haya teléfonos emparejados). |
| `PAIR_ACCEPTED` | — | ⚠️ | Tras él, la PC envía `SYNC_ALL_SETTINGS`, `QUEUE_AND_SUGGESTIONS_UPDATE`, `MUSIC_PROGRESS` (vía `REQUEST_PROGRESS` al renderer) y `STATE_CHANGED`. El teléfono navega a `MusicScreen` **en cada reconexión** (BUG-14). |
| `PAIR_REJECTED` | — | ✅ | |
| `SYNC_ALL_SETTINGS` | `playbackSettings{...,repeatMode}`, `autoplaySugeridas` | ✅ | |
| `MUSIC_PROGRESS` | `currentTime`, `duration`, `title`, `thumbnail`, `isPlaying` | ⚠️ | Cada 1 s mientras suena. No trae `videoId`, `author` ni índice: el teléfono saca el id del thumbnail con una regex (MEJ-19). |
| `MUSIC_ENDED` | — | 🕸️ | El teléfono solo actúa si `!isConnected`, cosa que nunca ocurre al recibir por socket. |
| `MUSIC_ERROR` | `videoId` | ✅ | |
| `SYNC_QUEUE_FROM_PC` / `RESTORE_QUEUE` | `queue[]` | ⚠️ | No incluye `currentIndex`. |
| `QUEUE_AND_SUGGESTIONS_UPDATE` | `queue[]`, `suggestedTracks[]`, `currentIndex`, `autoplaySugeridas` | ✅ | Es el mensaje más completo: debería ser el único de estado (MEJ-18). |
| `SUGGESTIONS_UPDATE` | `suggestedTracks[]` | ✅ | |
| `FORCE_DISCONNECT` | — | ✅ | Desde el botón "desconectar" de la PC. |
| `NOW_PLAYING` | `url` | ❌ | El teléfono no lo maneja. |
| `MUSIC_PLAY` | `url` | ❌ | El teléfono no lo maneja. |
| `SYNC_SETTINGS` | `repeatMode`, `autoplay` | ❌ | Se envía al cambiar la repetición desde la PC; el teléfono no lo maneja (BUG-25). |

### 2.3 Objeto `track`

```json
{ "videoId": "abc123xyz00", "title": "…", "author": "…", "thumbnailUrl": "https://…", "url": "https://www.youtube.com/watch?v=abc123xyz00", "duration": 213 }
```

`duration` en segundos (número). Hoy el teléfono a veces intenta mandar un `Duration` de Dart y el envío falla (BUG-13).

## 3. IPC Electron (main ⇄ renderer)

Expuesto en `window.electron` desde `src/preload/index.js`.

**Renderer → main**

| Canal | ¿Se maneja? | Notas |
|---|---|---|
| `PAIR_RESPONSE` | ✅ | |
| `MINIMIZE_APP`, `CLOSE_APP` | ✅ | |
| `TOGGLE_MAXIMIZE_APP` | ❌ | No hay handler en main (BUG-26). |
| `MUSIC_PROGRESS`, `MUSIC_ENDED`, `MUSIC_ERROR` | ✅ / ⚠️ | `MUSIC_ERROR` reinicia la cola (BUG-19). |
| `GET_TRUSTED_DEVICES`, `REMOVE_TRUSTED_DEVICE` (invoke) | ✅ | |
| `DISCONNECT_DEVICE` | ⚠️ | No reinicia el índice actual (BUG-28). |
| `BUSCAR_YOUTUBE` (invoke) | ⚠️ | Depende de Invidious (MEJ-15). |
| `PC_REPRODUCIR`, `PC_AGREGAR_COLA`, `PC_LIMPIAR_COLA`, `PC_SIGUIENTE`, `PC_ANTERIOR`, `PC_RECARGAR_SUGERIDAS` | ✅ | |
| `PC_ELIMINAR_COLA` | ⚠️ | No ajusta la reproducción si borras la canción actual (BUG-27). |
| `PC_TOGGLE_AUTOPLAY`, `PC_REPETICION` | ⚠️ | No se guardan (BUG-24). |
| `SET_PLAYBACK_SETTINGS_FROM_PC` | ✅ | Guarda y hace broadcast de `SYNC_ALL_SETTINGS`. |

**Main → renderer:** `SET_IP`, `PAIR_REQUEST_UI`, `CLIENT_CONNECTED`, `CLIENT_DISCONNECTED`, `MUSIC_PLAY`, `MUSIC_PLAY_WITH_CROSSFADE`, `MUSIC_PAUSE`, `MUSIC_STOP`, `SET_MUSIC_VOLUME`, `MUSIC_SEEK`, `APP_MINIMIZED`, `APP_RESTORED`, `APP_STATUS`, `REQUEST_PROGRESS`, `PLAYBACK_SETTINGS`.

Fase 3 (FEAT-03), desde la bandeja y los atajos globales: `ALTERNAR_REPRODUCCION` (play/pausa) y `CAMBIAR_VOLUMEN_MUSICA` (delta, ±10). `MUSIC_PLAY` admite `#t=N` para empezar en el segundo N sin crossfade. `CLOSE_APP` ahora oculta la ventana en la bandeja; para salir se usa «Salir» en el menú de la bandeja.

`PC_TOGGLE_PLAY` se eliminó en la Fase 0: el play/pausa de la PC se resuelve dentro del renderer (`App.jsx`) y el teléfono se entera por `MUSIC_PROGRESS`.

## 4. Protocolo 2 (Fase 2, 2026-11-29)

- **Versión:** `PAIR_REQUEST` y `PAIR_ACCEPTED` llevan `protocolVersion: 2` (`kProtocolVersion` en `socket_service.dart`, `PROTOCOL_VERSION` en `index.js`). El teléfono avisa si la PC es más vieja; la PC acepta teléfonos viejos y lo registra.
- **Identidad y QR:** `PAIR_REQUEST { deviceId, deviceName, token?, codigo? }`. Con el `codigo` del QR (`playaudio://emparejar?ip=…&puerto=…&codigo=…`, un solo uso) la PC acepta sin aviso. Al confiar en un teléfono (QR o «Confiar siempre») `PAIR_ACCEPTED` incluye un `token`; si el dispositivo guardado tiene token, se exige al reconectar.
- **Estado único (PC → teléfono):** `STATE_SNAPSHOT { protocolVersion, rev, queue, currentIndex, suggestedTracks, autoplaySugeridas, playbackSettings }` reemplaza a `SYNC_QUEUE_FROM_PC`, `QUEUE_AND_SUGGESTIONS_UPDATE`, `SUGGESTIONS_UPDATE` y `SYNC_ALL_SETTINGS` (el teléfono los sigue aceptando por compatibilidad). `rev` crece en cada envío.
- **Progreso:** `MUSIC_PROGRESS` añade `videoId`, `author` y `currentIndex`.
- **Pendiente de MEJ-18:** que `isPlaying` y la posición también vivan en main (hoy los decide el renderer).

## 4b. Propuesta original (referencia)

- `PAIR_REQUEST` con `deviceId` (UUID generado una vez y guardado en el teléfono), `deviceName` legible y `protocolVersion`. La PC responde con un `token` que el teléfono guarda; las reconexiones se autentican con ese token.
- Comandos explícitos: `MUSIC_RESUME`, `MUSIC_NEXT`, `MUSIC_PREVIOUS`, `PLAY_INDEX {index}`, `SET_REPEAT {mode: none|all|single}`, `SET_AUTOPLAY {value}`.
- Un único mensaje de estado `STATE_SNAPSHOT {rev, track, queue, currentIndex, isPlaying, position, duration, settings}`, enviado al conectar y en cada cambio. `MUSIC_PROGRESS` queda solo para la posición. `rev` permite descartar mensajes viejos.
- Toda la validación de mensajes en un solo sitio, en la PC (tipo y campos obligatorios). Se rechaza cualquier comando de un socket no emparejado.
