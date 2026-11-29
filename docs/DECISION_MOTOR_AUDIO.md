# Decisión: motor de audio del teléfono (BUG-39 → MEJ-01)

> Fecha: 2026-11-28 · Estado: **propuesta validada con un prototipo**, pendiente de implementar en la Fase 1.
> Teléfono de prueba: Honor LLY-NX3, Android 16. Red local de la PC.

## Contexto

Para que la música siga sonando con la app minimizada, el plan original de MEJ-01 era que `just_audio` (con `audio_service`) fuera el único motor, descargando el audio con `youtube_explode_dart`. Al probarlo apareció BUG-39: YouTube responde **403** al audio de muchos videoclips oficiales.

## Qué se probó

### 1. `youtube_explode_dart` (descarga directa del audio)

Script [`clientes_youtube_explode.dart`](prototipos/clientes_youtube_explode.dart), con la versión 3.1.0 y desde la misma red. Para cada cliente se pidieron 256 KB al inicio, a la mitad y al final del audio:

| Cliente | `HJ9Mzq_wYSc` (Junior H) | `kJQP7kiw5Fk` (Despacito) | `JGwWNGJdvx8` (Shape of You) | `dQw4w9WgXcQ` (Rick Astley) |
|---|---|---|---|---|
| `androidSdkless` (por defecto en 3.1.0) | inicio 206, mitad **403**, final **403** | igual | igual | 206 / 206 / 206 |
| `android` (el de la app) | inicio 206, mitad **403**, final **403** | igual | igual | 206 / 206 / 206 |
| `androidVr` | "unplayable" | "unplayable" | "unplayable" | 206 / 206 / 206 |
| `ios` | 403 en el manifest | 403 | 403 | 206 / 206 / 206 (+ HLS) |
| `safari`, `mweb` | fallan sin intérprete de JavaScript | | | |
| `tvSimplyEmbedded` | "unplayable" | | | |

**Conclusión:** para 3 de 4 videoclips no hay ningún cliente que permita descargar el audio completo. El patrón (solo funciona el primer ~1 MB) coincide con lo que la guía de PO Token de yt-dlp describe sin token. Actualizar la librería no lo resuelve. Generar PO tokens en la app es complejo y frágil.

### 2. Reproductor oficial de YouTube en un WebView + servicio de audio

Prototipo [`webview_audio_main.dart`](prototipos/webview_audio_main.dart):
- `audio_service` con un `AudioHandler` cuyo "motor" es la IFrame API de YouTube dentro de un `InAppWebView` (`flutter_inappwebview` 6.1.5, el mismo que ya usa la app a través de `youtube_player_flutter`).
- La página se carga como lo hace `youtube_player_flutter`: `baseUrl` `https://youtube-nocookie.com`, sin `origin`, user agent de escritorio. Con `baseUrl` `https://www.youtube.com` y `origin`, el reproductor dio **error 152**.
- `allowBackgroundAudioPlaying: true` (el WebView no se considera oculto al salir de la app) y un script que fuerza `document.visibilityState = 'visible'` en todos los frames.
- El estado del reproductor se envía a Dart cada segundo. "Cargando" (3) se trata como "sonando", y el servicio no se detiene en pausa (`androidStopForegroundOnPause: false`).

**Resultado con `HJ9Mzq_wYSc`** (el video que falla con `youtube_explode`):
- Suena en primer plano.
- Tras pulsar inicio siguió sonando **2 minutos sin cortes** (t = 25 → 144 s), incluido un "cargando" momentáneo.
- Android lo reporta como reproductor activo (`AAudio state:started`, `mutedState:none`) y la app conserva el foco de audio.

**Lección importante:** en un primer intento el servicio se detuvo durante un "cargando" y se reinició con la app ya en segundo plano. Android 16 ("AudioHardening") silenció entonces el audio y el reproductor se pausó a los ~30 s. **El servicio en primer plano debe arrancar con la app abierta y no soltarse hasta que el usuario pare.**

## Decisión

El motor de audio del teléfono pasa a ser **el reproductor oficial de YouTube en un WebView persistente**, controlado por un `AudioHandler` de `audio_service`. Es el mismo enfoque que ya funciona en la PC (iframes de la IFrame API).

- `just_audio`, `UncrashableYtStreamAudioSource` y la descarga con `youtube_explode` dejan de ser el motor. `youtube_explode` puede seguir usándose para **buscar** videos y sugerencias, que no dan 403.
- El "video de fondo" deja de ser un segundo motor: es el mismo WebView mostrado en grande cuando la app está abierta.
- El cambio de motor ocurre al empezar la Fase 1 (MEJ-01). El reparto de responsabilidades del diseño de [ANALISIS.md §4](ANALISIS.md#4-diseño-propuesto-reproducción-en-segundo-plano-teléfono) se mantiene: la cola en el handler, la UI solo observa, sesión de audio, etc.

## Consecuencias y riesgos

- **Términos de YouTube:** reproducir con el reproductor oficial es más defendible que descargar el audio. Aun así, mantenerlo sonando oculto en segundo plano es una función de YouTube Premium y va contra las condiciones de la API (el reproductor debe estar visible). Sirve para uso personal; **no conviene publicarlo en Play Store así.**
- **Consumo:** el WebView también decodifica video. Hay que medir la batería con el WebView pequeño (sin bajar de ~200×200, el mínimo que admite el reproductor) y probar a pedir la calidad más baja.
- **Videos que no permiten incrustarse** (errores 101/150): saltar a la siguiente canción, como ya hace la PC.
- **Anuncios:** el reproductor incrustado puede mostrarlos; el handler debe tolerar que aparezcan.
- **Muerte del proceso:** si Android mata la app, la música se corta, como en cualquier reproductor. Sigue aplicando MEJ-11 (optimización de batería).

## Implementación (Fase 1, 2026-11-29)

- `lib/services/motor_youtube.dart` (motor + `CapaMotorYoutube`), `lib/services/youtube_audio_handler.dart`, `MainActivity.kt` (auriculares y batería).
- **Lección 1:** con opacidad 0 Flutter no pinta la capa y el WebView nativo nunca se crea. Oculto, el WebView mide 640×360 por dentro pero se dibuja escalado a 1×1 px.
- **Lección 2:** el `Miniplayer` pinta un fondo con el `canvasColor` del tema que tapaba el video; se puso transparente.
- **Limitación:** cerrar la app desde recientes destruye el WebView y la música se corta (se vio con la app de prueba). Por eso `onTaskRemoved` detiene el servicio. Que sobreviva requeriría un WebView propio dentro del servicio nativo.

## Pendiente de comprobar antes de dar el motor por bueno

- [ ] Pantalla bloqueada durante 30 min (Doze).
- [ ] Play/pausa desde la notificación y la pantalla de bloqueo con el WebView como motor.
- [ ] Siguiente canción automática al terminar, con la app en segundo plano.
- [ ] Llamada entrante y desconexión de auriculares.
- [ ] Consumo de batería durante 30 min.
- [ ] Una pausa sin explicar en primer plano (t = 7 s) en una de las ejecuciones. Las demás no la repitieron; posiblemente fue un toque sobre el WebView, que en el prototipo era interactivo.
