# Análisis técnico: PlayAudio (móvil + PC)

> Fecha del análisis: 2026-11-28 · Rama: `DEV` · Commit base: `89e3833`
> Alcance: lectura del código. **No se ejecutó ninguna de las dos apps**; lo marcado como "probable" debe confirmarse en el dispositivo.
> Rutas: las del móvil son relativas a `mi_control_remoto/`, las de PC a `mi-app-pc/`.
> Este documento describe el código **tal como estaba** al analizarlo. Lo que ya se corrigió aparece en [CHANGELOG.md](CHANGELOG.md) y su estado en [PENDIENTES.md](PENDIENTES.md).

---

## 1. Resumen

**Objetivo del producto:** el usuario reproduce música (YouTube) desde el teléfono y puede mandarla a la PC. Se controla desde la PC o desde el teléfono, porque mientras juega no puede tener la app de PC al frente. En el teléfono la app debe seguir sonando en segundo plano como cualquier reproductor.

**Estado actual en pocas líneas:**

- Las dos apps funcionan por separado y se conectan por la red local (descubrimiento UDP + WebSocket). El emparejamiento se aprueba desde la PC.
- Los modos del teléfono son **excluyentes**: en la pantalla de inicio eliges "modo local" (suena en el teléfono) o "conectar a PC" (control remoto). No hay forma de pasar la música de uno a otro.
- En modo local el teléfono usa **dos motores de audio a la vez** (WebView de YouTube + `just_audio`) y alterna entre ellos al minimizar. Esa alternancia es la causa principal de los fallos de segundo plano.
- La PC reproduce con **dos iframes ocultos de YouTube** (A/B, para el crossfade) y busca canciones con instancias públicas de Invidious.
- Hay ajustes que se muestran pero **no hacen nada** (ecualizador, calidad de audio) y uno que hace otra cosa de lo que dice ("saltar silencio").

**Los 5 problemas más graves** (detalle en [PENDIENTES.md](PENDIENTES.md)):

1. **BUG-01:** la autoconexión al abrir la app, la conexión por IP manual y la reconexión al tocar un control usan el puerto **8080**, pero la PC escucha en el **47778**.
2. **BUG-02/03/04:** en modo local, el estado "video de fondo" existe en 4 sitios distintos y el del provider nunca se actualiza. Los botones play/pausa y anterior solo actúan sobre el WebView, y la UI no se entera de lo que pasa en la notificación.
3. **BUG-06/07/08:** en la PC el botón play/pausa no hace nada, la cola sale vacía si no hay teléfono conectado y "repetir canción" salta al final del video.
4. **BUG-09/10:** el servidor WebSocket acepta comandos de cualquier dispositivo de la red, aunque no esté emparejado (incluye el volumen maestro de Windows). La confianza se guarda por nombre de dispositivo, y en Android ese nombre suele ser `localhost` para todos los teléfonos.
5. **BUG-05:** el proxy de streaming del teléfono puede quedarse reintentando para siempre (gasta batería y provoca bloqueos 429 de YouTube).

---

## 2. Arquitectura actual

```mermaid
flowchart LR
  subgraph Movil["Teléfono · Flutter"]
    UI[Pantallas + GlobalPlayer]
    AP[AudioProvider<br/>1783 líneas]
    WV[WebView YouTube<br/>youtube_player_flutter]
    AH[AudioPlayerHandler<br/>audio_service + just_audio]
    SS[SocketService]
    DS[DiscoveryService]
    YT1[youtube_explode<br/>búsqueda, sugeridas, stream]
    GAPI[YouTube Data API<br/>Google Sign-In: likes, recomendados]
    LRC[LRCLIB<br/>letras]
  end

  subgraph PC["PC · Electron"]
    MAIN[Proceso main<br/>index.js: UDP, WS, cola, sugeridas]
    REN[Renderer React<br/>App.jsx + Reproductor.jsx]
    IFR[2 iframes YouTube ocultos<br/>A/B para crossfade]
    INV[Instancias Invidious<br/>búsqueda]
    LOUD[loudness<br/>volumen de Windows]
  end

  UI <--> AP
  AP --> WV
  AP --> AH
  AP --> SS
  AP --> DS
  AP --> YT1
  AP --> GAPI
  AP --> LRC
  DS -- "UDP broadcast :47777" --> MAIN
  SS <-- "WebSocket :47778 (JSON)" --> MAIN
  MAIN <-- IPC --> REN
  REN --> IFR
  MAIN --> INV
  MAIN --> LOUD
```

### 2.1 App móvil (`mi_control_remoto`)

- **Stack:** Flutter (SDK ^3.8.1), `provider`, `audio_service` 0.18 + `just_audio` 0.10, `youtube_player_flutter` (WebView), `youtube_explode_dart` 3.0.5, `google_sign_in` 6 + `googleapis`, `web_socket_channel`, `shared_preferences`, `miniplayer`.
- **Entrada:** `lib/main.dart` inicializa `AudioService` **antes** de `runApp` y monta `GlobalPlayer` como overlay sobre toda la navegación.
- **Estado:** todo vive en `lib/providers/audio_provider.dart`: conexión, descubrimiento, reproducción local, proxy remoto, búsqueda, sugeridas, historial, letras, likes, ajustes y navegación (con un `navigatorKey` global).
- **Pantallas:** `home_screen` (descubrir/conectar/modo local), `music_screen` + `music_screen_remote` (copias casi idénticas), `player_screen` + `player_screen_remote`, `player_settings_screen` (+ `_remote`), `playlist_detail_screen`, `settings_screen`.
- **Android:** el manifest usa directamente `AudioServiceActivity` (la `MainActivity.kt` no se usa), servicio `mediaPlayback` con `stopWithTask=false`. `applicationId` sigue siendo `com.example.mi_control_remoto` y el release se firma con la clave de debug.

#### Modo local (suena en el teléfono)

Al reproducir (`AudioProvider.playTrack`, `audio_provider.dart:1017`):

1. Si `videoFondoActivo` del **provider** es `true`, el WebView reproduce el video con sonido. A los 500 ms `just_audio` empieza a reproducir **la misma canción a volumen 0** ("preparación silenciosa", `audio_player_handler.dart:266`) para arrancar el servicio en primer plano. Al minimizar, `didChangeAppLifecycleState` hace el **handoff**: pausa el WebView, `just_audio` hace seek a la posición del WebView y sube el volumen (`audio_provider.dart:1123`). Al volver, se hace lo contrario.
2. Si es `false`, solo suena `just_audio` (`_playInBackground`, `audio_provider.dart:1173`).

**Lo que pasa en la práctica:** el `videoFondoActivo` del provider nunca se carga de preferencias (`_cargarVideoFondoPreference` no se llama) y nunca se cambia desde la UI (`setVideoFondoActivo` no se usa). El botón "Fondo animado" de `GlobalPlayer` cambia **su propia copia** del estado. Por eso el provider siempre toma la ruta 2 (solo `just_audio`), mientras que `GlobalPlayer` crea igualmente un `YoutubePlayerController` con `autoPlay: true` y sonido en modo local (`global_player.dart:92-105`). Lo esperable es doble audio o controles que no responden. **Hay que confirmarlo en el dispositivo** (BUG-02).

El audio de `just_audio` llega a través de `UncrashableYtStreamAudioSource` (`audio_player_handler.dart:19`), un `StreamAudioSource` que obtiene el manifest de `youtube_explode`, pide rangos HTTP a googlevideo y reintenta cuando se corta.

#### Modo remoto (controla la PC)

El teléfono no reproduce nada: `playTrack`, `addToQueue`, `removeFromQueue`, `reorderQueue`, etc. envían comandos por WebSocket. La PC devuelve progreso (`MUSIC_PROGRESS` cada segundo), cola y sugeridas. "Siguiente" y "anterior" no existen como comando: el teléfono los calcula con su copia de la cola y envía `PLAY_TRACK_FROM_REMOTE`. Ver [PROTOCOLO.md](PROTOCOLO.md).

### 2.2 App de PC (`mi-app-pc`)

- **Stack:** Electron 39, electron-vite 5, React 19, `ws` 8, `loudness` (volumen del sistema), IFrame API de YouTube.
- **Proceso main** (`src/main/index.js`, 1008 líneas):
  - Servidor UDP en `47777` que responde a `DISCOVER_PLAYAUDIO_REQUEST` con hostname, IP (elegida por heurística) y puerto `47778`.
  - Servidor WebSocket en `47778` con emparejamiento (modal en la PC, opción "confiar") y la **cola maestra** (`currentQueue`, `currentTrackIndex`, `suggestedTracks`).
  - Sugeridas: búsquedas "artista + music" en una lista fija de instancias Invidious.
  - Volumen maestro de Windows con `loudness`, con un sondeo cada segundo.
  - En producción sirve el renderer con un servidor HTTP local en puerto aleatorio. Así el iframe de YouTube tiene un origen válido.
  - Persistencia en `userData`: `trusted_devices.json` y `playback_settings.json`.
- **Renderer** (`src/renderer/src`): `App.jsx` (estado de UI, modales), `Reproductor.jsx` (motor con 2 iframes ocultos y crossfade por volumen), `BuscadorYoutube`, `BarraReproduccion`, `PanelCola`, `VentanaEstadoFlotante`, `VentanaAjustesFlotante`.
- **Ventana:** sin marco, maximizada. `webSecurity: false`, `sandbox: false`, `contextIsolation: true`. Al minimizar se aplica la clase `optimized-mode`.
- **Build:** `build:win` falla porque el icono (618×430, no cuadrado) no es válido para NSIS (`build_log_final.txt`).

### 2.3 Emparejamiento (flujo actual)

```mermaid
sequenceDiagram
  participant M as Teléfono
  participant P as PC (main)
  participant R as PC (renderer)
  M->>P: UDP broadcast "DISCOVER_PLAYAUDIO_REQUEST" (x3)
  P-->>M: DISCOVER_RESPONSE {hostname, ip, port:47778}
  M->>P: WebSocket connect ws://ip:47778
  M->>P: PAIR_REQUEST {deviceName:"Movil Flutter"} (callback onConnectionChange)
  M->>P: PAIR_REQUEST {deviceName: Platform.localHostname} (connect)
  alt nombre en trusted_devices.json
    P-->>M: PAIR_ACCEPTED + SYNC_ALL_SETTINGS
  else no confiable
    P->>R: PAIR_REQUEST_UI (una vez por cada PAIR_REQUEST)
    R->>P: PAIR_RESPONSE {accepted, trusted}
    P-->>M: PAIR_ACCEPTED o PAIR_REJECTED
  end
  M->>P: GET_QUEUE_AND_SUGGESTIONS, GET_CURRENT_STATE, SYNC_SETTINGS, SYNC_PLAYBACK_SETTINGS
```

Problemas del flujo: se envían dos `PAIR_REQUEST` con nombres distintos, los comandos no exigen emparejamiento y el teléfono pisa los ajustes de la PC al conectar (BUG-09, BUG-10, BUG-12).

---

## 3. Problemas por área

Resumen de lo encontrado. Cada problema tiene su ID en [PENDIENTES.md](PENDIENTES.md).

### 3.1 Teléfono: reproducción y segundo plano

| ID | Problema |
|---|---|
| BUG-02 | `videoFondoActivo` duplicado en provider, `GlobalPlayer`, `PlayerScreen` y `PlayerScreenRemote`. El del provider nunca cambia. |
| BUG-03 | Play/pausa y "anterior" del reproductor global actúan solo sobre el WebView. "Anterior" nunca retrocede de canción. |
| BUG-04 | Pausar desde la notificación, la pantalla de bloqueo o los auriculares no actualiza la UI: el provider solo escucha la posición del handler. |
| BUG-05 | Bucle infinito de reintentos en el proxy de streaming. |
| BUG-15 | Al deslizar la app desde recientes se destruye el reproductor. |
| BUG-16 | La "preparación silenciosa" descarga el audio dos veces y puede disparar `nextTrack()` sola. |
| BUG-17 | El modo mezcla local solo salta antes de tiempo, puede saltar varias veces y no funciona en segundo plano. |
| BUG-35 | Puede elegirse una pista de audio doblada (no se filtra la pista original). |
| BUG-36 | Conviven 2 o 3 implementaciones del reproductor en modo local (overlay global, `MiniPlayer` y `PlayerScreen`). |
| MEJ-05/06 | Se piden 2 manifests por cada petición o seek. `audio_session` no está configurado (llamadas, desconectar auriculares). |

### 3.2 Teléfono: conexión y sincronización

| ID | Problema |
|---|---|
| BUG-01 | Puerto 8080 en autoconexión, IP manual y `_executeWhenConnected`. Esto además rompe la reconexión automática. |
| BUG-10 | Doble `PAIR_REQUEST` y confianza por nombre (`localhost` en Android). |
| BUG-11 | Nombres de repetición distintos: el teléfono usa `off/list/single` y la PC `none/all/single`. |
| BUG-12 | Al conectar, el teléfono sobrescribe los ajustes de la PC. |
| BUG-13 | `Duration` no se puede serializar en `SYNC_QUEUE` / `SYNC_SUGGESTIONS` y el mensaje se descarta sin avisar. |
| BUG-14 | Cada reconexión navega a `MusicScreen` y pierdes la pantalla en la que estabas. |
| BUG-18 | "Agregar playlist a la cola" en modo remoto reemplaza la cola de la PC. |
| BUG-29 | El descubrimiento usa la IP del mensaje en vez de la IP de origen del paquete UDP. |
| BUG-37 | Reordenar la cola en modo remoto queda desfasado una posición al arrastrar hacia abajo. |

### 3.3 PC

| ID | Problema |
|---|---|
| BUG-06 | El botón play/pausa no hace nada (el renderer no escucha `PC_TOGGLE_PLAY`). |
| BUG-07 | Sin teléfono conectado, la cola y la canción actual salen vacías. |
| BUG-08 | `#t=Date.now()` se interpreta como segundo de inicio, así que "repetir canción" y "reproducir otra vez" saltan al final. |
| BUG-09 | Comandos WebSocket sin comprobar `ws.isPaired`. |
| BUG-19 | Un error de video reinicia la cola desde la primera canción. |
| BUG-20 | "Saltar silencio" recorta 10 s al inicio y al final y puede saltar varias canciones. |
| BUG-21 | Ecualizador y calidad de audio sin efecto (también en el teléfono). |
| BUG-22 | Sin instancia única: una segunda instancia choca con los puertos y se cierra con error. |
| BUG-23 | El instalador de Windows no se genera (icono inválido). |
| BUG-24/25 | Ajustes que no se guardan. Repetición que no llega al teléfono. |
| MEJ-14/15/16 | 2 iframes de YouTube decodificando video mientras juegas, Invidious inestable, sondeo de volumen cada segundo. |

### 3.4 Código y mantenimiento

- `AudioProvider` concentra casi todo (1783 líneas); `index.js` de PC tiene 1008. Ver MEJ-02 y MEJ-21.
- Pantallas duplicadas casi al 100 %: `music_screen` y `music_screen_remote` solo se diferencian en el nombre de la clase y un `if`. Ver MEJ-03.
- Cada tick de posición hace `notifyListeners()` y reconstruye todo lo que escucha el provider. Ver MEJ-04.
- El test por defecto (contador) está roto; no hay tests reales. Ver BUG-32.
- En el repo hay archivos de depuración versionados: `out3.txt` (con una URL de googlevideo que contiene una IP pública), `android_log.txt` y `build_log*.txt`. Ver BUG-33.

---

## 4. Diseño propuesto: reproducción en segundo plano (teléfono)

> **Actualizado el 2026-11-28:** YouTube bloquea (403) la descarga directa del audio de muchos videoclips (BUG-39). El motor único será el **reproductor oficial de YouTube en un WebView persistente** controlado por `audio_service`, no `just_audio`. Ver [DECISION_MOTOR_AUDIO.md](DECISION_MOTOR_AUDIO.md). El resto de esta sección sigue valiendo.

**Idea central:** un solo motor de audio. `AudioPlayerHandler` (audio_service + just_audio) **siempre** produce el sonido en modo local. El video de fondo pasa a ser solo decoración.

```mermaid
flowchart TB
  subgraph UI["UI (puede estar cerrada)"]
    P[Pantallas / GlobalPlayer]
    V[WebView de video<br/>SIEMPRE silenciado<br/>opcional]
  end
  subgraph SVC["Servicio en primer plano"]
    H[AudioPlayerHandler<br/>cola, índice, repetir, siguiente]
    J[just_audio]
    S[StreamAudioSource<br/>caché de URL + reintentos limitados]
  end
  N[Notificación / pantalla de bloqueo /<br/>auriculares / Bluetooth / Android Auto]

  P -- comandos --> H
  H -- "playbackState, mediaItem, queue" --> P
  H --> J --> S
  N <--> H
  H -. "posición cada ~1 s" .-> V
```

Reglas del diseño:

1. **La cola vive en el handler.** Se usan `queue`, `skipToQueueItem`, `skipToNext` y `skipToPrevious` de audio_service. Así "siguiente" desde la notificación funciona aunque la UI no esté montada.
2. **La UI solo observa.** El provider (o sus sustitutos, MEJ-02) se suscribe a `playbackState`, `mediaItem` y `queue` y no guarda su propia copia de `isPlaying` ni de la posición.
3. **Video de fondo silenciado:** si está activo, el WebView se crea con `mute: true` y se sincroniza con la posición del handler (corrige solo si se desvía más de 1–2 s). Se pausa al ir a segundo plano. Nunca genera audio. Desaparecen el handoff y la "preparación silenciosa".
4. **Sesión de audio:** `AudioSession.instance.configure(AudioSessionConfiguration.music())`, pausar con `becomingNoisyEventStream` (al desconectar auriculares) y gestionar interrupciones (llamadas, otras apps).
5. **Cerrar desde recientes:** si está sonando, sigue sonando. Si está en pausa, `stop()` y se cierra el servicio.
6. **Stream robusto:** caché del manifest y de la URL por `videoId` (las URLs de googlevideo duran horas), reintentos con límite y espera creciente, y error claro hacia la UI con salto automático a la siguiente.
7. **Fabricantes agresivos** (el log del repo es de un Huawei/Honor): pantalla de ayuda que explique cómo excluir la app de la optimización de batería. Opcionalmente, pedir `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`.

**Checklist de verificación manual** (hacer en el dispositivo real tras el cambio):

- [ ] Reproducir, minimizar y bloquear pantalla: suena 30 min seguidos y avanza de canción sola.
- [ ] Play/pausa/siguiente/anterior desde la notificación y la pantalla de bloqueo, y la UI se actualiza al volver.
- [ ] Botones de auriculares cableados y Bluetooth.
- [ ] Desconectar auriculares: pausa.
- [ ] Llamada entrante: pausa y retoma (o baja el volumen) según el ajuste.
- [ ] Abrir un juego pesado en el teléfono durante 10 min: la música no se corta.
- [ ] Cerrar la app desde recientes estando en reproducción y estando en pausa.
- [ ] Con "video de fondo" activo: nunca hay doble audio y el video va sincronizado.

---

## 5. Diseño propuesto: controlar mientras juegas

El usuario juega en la PC con la app de PC minimizada y el teléfono bloqueado o en otra app. Eso pide dos cosas:

**En el teléfono (modo remoto):** una notificación multimedia que refleje lo que suena en la PC (carátula, título, play/pausa, siguiente, anterior y barra de progreso). Así se controla la PC sin abrir la app (FEAT-02).

- Implementación: el mismo `AudioHandler` en "modo remoto". No reproduce audio: publica `mediaItem` y `playbackState` con lo que llega de `MUSIC_PROGRESS`, y sus `play`/`pause`/`skipToNext` envían comandos WebSocket.
- Mantiene vivo el WebSocket en segundo plano gracias al servicio en primer plano. Hay que revisar qué tipo de servicio permite Android 14+ para este caso (`mediaPlayback` frente a `connectedDevice`).
- Requiere los comandos explícitos `MUSIC_NEXT`, `MUSIC_PREVIOUS` y `MUSIC_RESUME` en el protocolo (MEJ-22).

**En la PC:** controles que funcionen sin sacar el juego de primer plano (FEAT-03).

- Atajos globales (`globalShortcut`): teclas multimedia y una combinación configurable (por ejemplo `Ctrl+Alt+→`).
- Icono en la bandeja del sistema con menú de control. Cerrar la ventana minimiza a la bandeja.
- Modo de bajo consumo real al minimizar (MEJ-14) y sin sondeos innecesarios (MEJ-16).

**Pasar la música de un lado a otro (FEAT-01):** botón "Enviar a PC" en el teléfono (manda cola + índice + posición y pausa el teléfono) y "Traer al teléfono" (al revés), sin pasar por la pantalla de inicio. Hoy los modos son excluyentes.

---

## 6. Plan: splash animado con HyperFrames

**Situación actual:** `flutter_native_splash` muestra `assets/LogoSinTexto.PNG` sobre `#0F0F1A`, también en Android 12+ (`android12splash.png`). El logo mide 618×430 y no es cuadrado, así que en el splash de Android 12 (icono dentro de un círculo) y en el icono adaptativo queda recortado o pequeño.

**Qué es HyperFrames:** framework de código abierto de HeyGen que convierte composiciones HTML/CSS/JS con animaciones controlables en el tiempo (por ejemplo GSAP) en video MP4 determinista. Se renderiza con su CLI (`npx hyperframes render ... --output ...mp4`). Fuentes: [repositorio](https://github.com/heygen-com/hyperframes), [documentación](https://developers.heygen.com/hyperframes-overview).

**Propuesta (FEAT-05):**

1. **Logo cuadrado:** exportar una versión cuadrada del logo (con margen de seguridad para el círculo de Android 12) para el icono del launcher, el splash nativo y el icono de Windows (resuelve también BUG-23).
2. **Composición HyperFrames** en `branding/splash/` (carpeta nueva): HTML + CSS + GSAP, 1080×1080 o 1080×1920, de 2 a 2,5 s, fondo sólido `#0F0F1A`. Idea: barras de ecualizador o ondas que se forman y revelan el logo, con brillo cian `#00C6FF` / `#0072FF` (los colores que ya usa la app).
3. **Render:** MP4 H.264 con el **mismo fondo sólido** que el splash nativo (sin canal alfa, para evitar problemas de transparencia en Android). Objetivo: menos de 1 MB. El **primer fotograma** debe coincidir con la imagen del splash nativo para que la transición no se note.
4. **Flutter:**
   - El splash nativo queda como está, pero con el logo cuadrado (primer fotograma).
   - En `main()`: `FlutterNativeSplash.preserve(...)`, luego `runApp` con una `SplashScreen` que inicializa `video_player` con el asset, retira el splash nativo cuando el video está listo y lo reproduce.
   - En paralelo, la inicialización que hoy bloquea antes de `runApp` (`AudioService.init`, preferencias, autoconexión).
   - Navegar a Home cuando terminen **las dos cosas** (video e inicialización), con un límite de seguridad (por ejemplo 4 s) y la opción de saltarlo con un toque.
5. **Alternativa más ligera:** si el MP4 pesa o tarda en arrancar en gama baja, exportar la misma animación como secuencia de PNG o rehacerla en Lottie. HyperFrames sigue sirviendo para diseñarla y previsualizarla.
6. **PC (opcional):** reutilizar el mismo MP4 como intro de la app de Electron.

---

## 7. Riesgos y dependencias externas

- **Extracción de streams de YouTube** (`youtube_explode` en el teléfono, iframes en la PC): reproducir audio extraído fuera del reproductor oficial va contra los términos de servicio de YouTube y se rompe cada vez que YouTube cambia algo (los 403/429 del código ya lo muestran). Conviene aislarlo en un único servicio fácil de actualizar y no distribuir la app en Play Store con esta función sin revisarlo.
- **Invidious:** las instancias públicas cambian, se caen o desactivan la API. La búsqueda y las sugeridas de la PC dependen por completo de ellas (MEJ-15).
- **Cuota de YouTube Data API:** `search.list` cuesta 100 unidades. Las recomendaciones hacen hasta 3 búsquedas en cada inicio (cuota diaria por defecto: 10.000 unidades por proyecto). Además, Google Sign-In exige registrar el SHA-1 y el `applicationId` definitivo (MEJ-10, MEJ-12).
- **Optimización de batería de los fabricantes:** puede matar el servicio aunque el código esté bien (punto 7 de la sección 4).
- **Red local:** el firewall de Windows puede bloquear 47777/47778 la primera vez. Si hay VPN, Hyper-V o WSL, la IP que anuncia la PC puede ser la equivocada (BUG-29, MEJ-20).
