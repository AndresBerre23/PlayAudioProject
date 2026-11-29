# Pendientes

Lista de trabajo del proyecto. Origen: análisis del 2026-11-28 (ver [ANALISIS.md](ANALISIS.md)).

- **El estado se lleva solo en las tablas de resumen** (⬜ pendiente · 🔄 en progreso o hecho en parte · 🧪 hecho en código, falta probarlo en el teléfono o la PC · ✅ hecho y probado · ⏸️ descartado). El detalle de abajo describe el problema y la propuesta original; lo que se hizo de verdad está en [CHANGELOG.md](CHANGELOG.md).
- Al cerrar un ítem, regístralo en [CHANGELOG.md](CHANGELOG.md).
- Prioridad: **P0** rompe el flujo principal · **P1** importante · **P2** mejora notable · **P3** opcional.
- Rutas: `lib/…` es `mi_control_remoto/lib/…` y `src/…` es `mi-app-pc/src/…`.
- "Verificar" significa que sale de leer el código y hay que confirmarlo en el dispositivo antes o durante el arreglo.

---

## Orden de trabajo sugerido

| Fase | Objetivo | Ítems |
|---|---|---|
| 0 | Desbloquear lo básico (cambios pequeños) | BUG-01, BUG-05, BUG-06, BUG-07, BUG-09, BUG-22, BUG-23, BUG-33 · añadido al probar: BUG-38, BUG-40 |
| 1 | Segundo plano sólido en el teléfono | MEJ-01 con el motor WebView decidido en [DECISION_MOTOR_AUDIO.md](DECISION_MOTOR_AUDIO.md) (cierra BUG-02, 03, 04, 15, 16, 17 y 39), MEJ-06, MEJ-11, BUG-36 |
| 2 | Protocolo y sincronización fiables | MEJ-18, MEJ-22, MEJ-23, FEAT-04 (cierra BUG-10), BUG-08, 11, 12, 13, 18, 19, 25, 29, 37 |
| 3 | Control mientras juegas | FEAT-02, FEAT-03, FEAT-01, MEJ-14, MEJ-16 |
| 4 | Splash animado e identidad (independiente, puede ir en paralelo) | FEAT-05 |
| 5 | Calidad del código | MEJ-02, MEJ-03, MEJ-04, MEJ-21, MEJ-24 y el resto de P2/P3 |
| 6 | Funciones extra | FEAT-06 en adelante |

---

## 1. Bugs (qué hay que arreglar)

### Resumen

| ID | P | Área | Título | Estado |
|---|---|---|---|---|
| BUG-01 | P0 | Móvil | La autoconexión, la IP manual y la reconexión usan el puerto 8080 | ✅ |
| BUG-02 | P0 | Móvil | `videoFondoActivo` duplicado: el provider nunca cambia y conviven dos motores de audio | ✅ |
| BUG-03 | P0 | Móvil | Play/pausa y "anterior" locales actúan solo sobre el WebView | 🧪 |
| BUG-04 | P1 | Móvil | La UI no refleja los cambios hechos desde la notificación, el bloqueo o los auriculares | ✅ |
| BUG-05 | P0 | Móvil | Bucle infinito de reintentos en el proxy de streaming | ⏸️ |
| BUG-06 | P0 | PC | El botón play/pausa de la PC no hace nada | ✅ |
| BUG-07 | P0 | PC | Sin teléfono conectado, la cola y la canción actual salen vacías | ✅ |
| BUG-08 | P1 | PC | `#t=Date.now()` se usa como segundo de inicio: repetir y reanudar saltan al final | ✅ |
| BUG-09 | P0 | PC | El WebSocket acepta comandos de dispositivos no emparejados | ✅ |
| BUG-10 | P1 | Ambos | Doble `PAIR_REQUEST` y confianza por nombre (`localhost` en Android) | ✅ |
| BUG-11 | P1 | Ambos | Los modos de repetición se llaman distinto en cada app (`list` frente a `all`) | ✅ |
| BUG-12 | P1 | Ambos | Al conectar, el teléfono pisa los ajustes de la PC | 🧪 |
| BUG-13 | P1 | Móvil | `Duration` no serializable en `SYNC_QUEUE` / `SYNC_SUGGESTIONS` | 🧪 |
| BUG-14 | P2 | Móvil | Cada reconexión navega a `MusicScreen` | 🧪 |
| BUG-15 | P1 | Móvil | Cerrar la app desde recientes destruye el reproductor | 🔄 |
| BUG-16 | P2 | Móvil | La "preparación silenciosa" descarga el audio dos veces y puede saltar de canción sola | ✅ |
| BUG-17 | P2 | Móvil | El modo mezcla local salta varias veces y no funciona en segundo plano | 🧪 |
| BUG-18 | P1 | Móvil | "Agregar playlist a la cola" en modo remoto reemplaza la cola de la PC | 🧪 |
| BUG-19 | P1 | PC | Un error de video reinicia la cola desde la primera canción | 🧪 |
| BUG-20 | P1 | PC | "Saltar silencio" recorta 10 s al inicio y al final y puede saltar varias canciones | ⬜ |
| BUG-21 | P2 | Ambos | Ecualizador y calidad de audio no tienen ningún efecto | ⬜ |
| BUG-22 | P1 | PC | Sin instancia única: la segunda instancia choca con los puertos y se cierra | ✅ |
| BUG-23 | P1 | PC | El instalador de Windows no se genera (icono inválido) | ✅ |
| BUG-24 | P2 | PC | Autoplay y repetición no se guardan en disco | ✅ |
| BUG-25 | P2 | Ambos | Cambiar la repetición en la PC no llega al teléfono | 🧪 |
| BUG-26 | P3 | PC | `TOGGLE_MAXIMIZE_APP` sin handler | ⬜ |
| BUG-27 | P2 | PC | Borrar la canción actual desde la PC no ajusta la reproducción | ⬜ |
| BUG-28 | P2 | PC | "Desconectar dispositivo" no reinicia el índice actual | ⬜ |
| BUG-29 | P2 | Ambos | El descubrimiento anuncia una IP elegida por heurística (VPN, Hyper-V, WSL) | 🧪 |
| BUG-30 | P3 | Ambos | Mensajes que nadie maneja (`NOW_PLAYING`, `MUSIC_PLAY`, `MUSIC_ENDED`) | ✅ |
| BUG-31 | P2 | Móvil | Insignia de depuración "BG/NO-BG" visible en el mini reproductor | ✅ |
| BUG-32 | P3 | Móvil | El test por defecto (contador) está roto | ⬜ |
| BUG-33 | P1 | Repo | Archivos de depuración versionados (uno con una IP pública) | ✅ |
| BUG-34 | P3 | PC | `setAppUserModelId('com.electron')` en lugar del appId real | ⬜ |
| BUG-35 | P2 | Móvil | Posible elección de una pista de audio doblada | ⏸️ |
| BUG-36 | P1 | Móvil | Dos o tres reproductores a la vez en modo local (verificar) | ✅ |
| BUG-37 | P2 | Ambos | Reordenar la cola en remoto queda desfasado una posición | 🧪 |
| BUG-38 | P0 | PC | Con el modo mezcla activo, la reproducción no arranca o se pausa sola | ✅ |
| BUG-39 | P0 | Móvil | YouTube responde 403 al audio de algunos videos: en segundo plano no suena | ✅ |
| BUG-40 | P0 | Móvil | Bucle de reconexión mientras la PC no aprueba el emparejamiento | ✅ |
| BUG-41 | P1 | PC | Tras cada crossfade se informa "pausado" y se deja de enviar el progreso | ✅ |

### Detalle

#### BUG-01 · P0 · Móvil: la autoconexión, la IP manual y la reconexión usan el puerto 8080
- **Dónde:** `lib/providers/audio_provider.dart:424` (`connect(ip, {port = 8080})`), llamadas en `:372` (autoconexión al abrir), `:792` (`_executeWhenConnected`), `lib/screens/home_screen.dart:371,375` (IP manual). `lib/services/socket_service.dart:35-36`.
- **Problema:** la PC escucha en `47778` (`src/main/index.js:313`), así que esas tres rutas nunca conectan. Además, cuando la conexión se cae y tocas cualquier control, `_executeWhenConnected` llama a `connect(_ip)`. Eso sobrescribe `_lastPort` del `SocketService` con 8080, y la reconexión automática (que sí usaba 47778) deja de funcionar para siempre.
- **Propuesta:** constante única `kPcPort = 47778`. Guardar IP **y** puerto en preferencias. Que `_executeWhenConnected` no reconecte por su cuenta: dejar que `SocketService` reintente y encolar o descartar el comando.

#### BUG-02 · P0 · Móvil: `videoFondoActivo` duplicado y dos motores de audio
- **Dónde:** `lib/providers/audio_provider.dart:91-116` (nunca se llama `_cargarVideoFondoPreference` ni `setVideoFondoActivo`), `:1084-1102`. `lib/widgets/global_player.dart:36, 92-105, 525-528`. `lib/screens/player_screen.dart:31`. `lib/screens/player_screen_remote.dart:30`.
- **Problema:** hay 4 copias del estado. El botón "Fondo animado" solo cambia la de `GlobalPlayer`. El provider siempre reproduce con `just_audio`, mientras `GlobalPlayer` crea el WebView con `autoPlay: true` y sonido en modo local. Probable doble audio y controles desincronizados (verificar).
- **Propuesta:** se resuelve con MEJ-01: un único motor de audio, y el video siempre silenciado como decoración. Una sola fuente del ajuste.

#### BUG-03 · P0 · Móvil: play/pausa y "anterior" locales actúan solo sobre el WebView
- **Dónde:** `lib/widgets/global_player.dart:162-184`.
- **Problema:** en modo local, `_handlePlayPause` pausa o reanuda el `YoutubePlayerController`, no `just_audio`. `_handlePrevious` solo hace `seekTo(0)` y nunca va a la canción anterior.
- **Propuesta:** que la UI llame siempre a `provider.togglePlayPause()` y `provider.previousTrack()`, y que esos métodos hablen con el handler (MEJ-01).

#### BUG-04 · P1 · Móvil: la UI no refleja la notificación, la pantalla de bloqueo ni los auriculares
- **Dónde:** `lib/providers/audio_provider.dart:272-291`.
- **Problema:** el provider solo escucha `AudioService.position`. Si pausas desde la notificación, `_isPlayingMusic` sigue en `true` y el icono queda mal.
- **Propuesta:** suscribirse a `audioHandler.playbackState` y `mediaItem` como fuente de verdad (MEJ-01).

#### BUG-05 · P0 · Móvil: bucle infinito de reintentos en el proxy de streaming
- **Dónde:** `lib/services/audio_player_handler.dart:52-114`.
- **Problema:** la excepción "Max retries" (`:95`) se lanza dentro del `try` y la atrapa su propio `catch` (`:108`), y lo mismo pasa con cualquier HTTP ≥ 400 (`:99`). Resultado: se reintenta cada 2 s para siempre. Una respuesta 416 con cuerpo vacío también se trata como éxito sin avanzar `currentStart`, y vuelve a entrar al bucle. Gasta batería y provoca bloqueos 429.
- **Propuesta:** contador de reintentos global con espera creciente y límite. Lanzar el error fuera del bucle para que `just_audio` lo reporte. Tratar 416 como fin. Combinar con MEJ-05.

#### BUG-06 · P0 · PC: el botón play/pausa no hace nada
- **Dónde:** `src/main/index.js:1003-1008`, `src/preload/index.js:32`, `src/renderer/src/App.jsx:179-185`.
- **Problema:** el renderer envía `PC_TOGGLE_PLAY` y main lo reenvía al renderer, pero el preload no expone un listener para ese canal y nadie lo recibe.
- **Propuesta:** como el estado `isPlaying` vive en `App.jsx`, alternarlo ahí directamente (`setIsPlaying(p => !p)`) y avisar a main para que informe al teléfono. Lo ideal es que el estado de reproducción viva en main (MEJ-18).

#### BUG-07 · P0 · PC: sin teléfono conectado, la cola y la canción actual salen vacías
- **Dónde:** `src/renderer/src/App.jsx:51` (`colaActiva`), `:132-175`, `:232`.
- **Problema:** con `connectedClients === 0` se usa `colaLocal`, pero `colaLocal` solo se llena en ramas `else` que nunca se ejecutan, porque `window.electron.pc*` siempre existe. El panel de cola y la barra de reproducción quedan vacíos al usar la PC sola.
- **Propuesta:** usar siempre `appStatus.queue` y `appStatus.currentTrackIndex` (la cola de main) y borrar `colaLocal`.

#### BUG-08 · P1 · PC: `#t=Date.now()` se interpreta como segundo de inicio
- **Dónde:** `src/renderer/src/App.jsx:70`, efecto "Detector de cambio de URL" en `src/renderer/src/components/Reproductor.jsx` (~L330).
- **Problema:** para forzar el re-render se añade `#t=<timestamp en ms>` a la URL. Cuando el video es el mismo, el reproductor lee el primer `#t=` como segundo de inicio y hace `seekTo(1.7e12)`, es decir, salta al final. Afecta a "repetir canción" (`avanzarEnCola` con `single`), a volver a pulsar la misma canción y a reanudar desde el teléfono cuando la posición es 0.
- **Propuesta:** no mezclar el "nonce" con el tiempo. Pasar `{url, startAt, nonce}` como objeto, o usar comandos `MUSIC_RESUME` / `MUSIC_RESTART` (MEJ-22).

#### BUG-09 · P0 · PC: el WebSocket acepta comandos de dispositivos no emparejados
- **Dónde:** `src/main/index.js:399-552`.
- **Problema:** `ws.isPaired` se asigna pero nunca se comprueba. Cualquier equipo de la red puede cambiar el volumen maestro de Windows, silenciarlo o manejar la cola.
- **Propuesta:** antes del `switch` de comandos, `if (!ws.isPaired) return` (solo `PAIR_REQUEST` puede pasar). Validar los campos de cada mensaje.

#### BUG-10 · P1 · Ambos: doble `PAIR_REQUEST` y confianza por nombre
- **Dónde:** `lib/providers/audio_provider.dart:201-206` y `:434-440`. `src/main/index.js:366-397`, `:612-616`.
- **Problema:** en cada conexión se envían dos `PAIR_REQUEST`: uno con `'Movil Flutter'` y otro con `Platform.localHostname`. Si el dispositivo no es de confianza, la PC muestra dos modales. La confianza se guarda por nombre, y en Android `Platform.localHostname` suele devolver `localhost`, así que todos los teléfonos parecen el mismo dispositivo.
- **Propuesta:** un solo `PAIR_REQUEST` con un `deviceId` (UUID persistente) y un nombre legible (modelo del dispositivo). La PC entrega un token y la confianza se guarda por `deviceId` + token. Ver FEAT-04 y [PROTOCOLO.md](PROTOCOLO.md) §4.

#### BUG-11 · P1 · Ambos: los modos de repetición se llaman distinto
- **Dónde:** `lib/providers/audio_provider.dart:1737` (envía `off`/`list`/`single`). `src/main/index.js:653-662` (espera `none`/`all`/`single`).
- **Problema:** "Repetir lista" activado desde el teléfono no funciona en la PC.
- **Propuesta:** un solo vocabulario (`none`/`all`/`single`) con conversión explícita en el teléfono.
- **Confirmado (2026-11-28):** el `playback_settings.json` de la PC tenía `repeatMode: "off"`, un valor que solo usa el teléfono y la PC no reconoce.

#### BUG-12 · P1 · Ambos: al conectar, el teléfono pisa los ajustes de la PC
- **Dónde:** `lib/providers/audio_provider.dart:211`, `:448-449` (contradice el comentario de `:582`). `src/main/index.js:418-439`.
- **Problema:** la PC envía `SYNC_ALL_SETTINGS` y, 500 ms después, el teléfono manda `SYNC_SETTINGS` y `SYNC_PLAYBACK_SETTINGS` con sus valores locales. El `autoplaySugeridas` del teléfono ni siquiera se guarda (`_guardarSettings`).
- **Propuesta:** en modo remoto, la PC es la fuente de verdad. El teléfono solo envía cambios cuando el usuario toca un ajuste.

#### BUG-13 · P1 · Móvil: `Duration` no serializable
- **Dónde:** `lib/providers/audio_provider.dart:1749` y `:1773`. El error se traga en `lib/services/socket_service.dart:129-137`.
- **Problema:** `jsonEncode` falla con `Duration` y el mensaje se descarta sin avisar.
- **Propuesta:** `TrackInfo.toJson()` / `fromJson()` con `duration` en segundos, y usarlos en todos los envíos.

#### BUG-14 · P2 · Móvil: cada reconexión navega a `MusicScreen`
- **Dónde:** `lib/providers/audio_provider.dart:579-585`.
- **Problema:** `PAIR_ACCEPTED` siempre hace `pushReplacement(MusicScreen)`. Si estabas en una playlist o en ajustes y se cae el WiFi un momento, te saca de ahí.
- **Propuesta:** navegar solo en el primer emparejamiento. Mejor aún, que la UI reaccione al estado (MEJ-08).

#### BUG-15 · P1 · Móvil: cerrar desde recientes destruye el reproductor
- **Dónde:** `lib/services/audio_player_handler.dart:252-257`.
- **Problema:** `onTaskRemoved` hace `stop()` + `dispose()` del player. Se corta la música y, si el proceso sobrevive, el handler queda inservible.
- **Propuesta:** si está sonando, seguir sonando. Si está en pausa, `stop()` sin `dispose()`.

#### BUG-16 · P2 · Móvil: la "preparación silenciosa" duplica la descarga y salta sola
- **Dónde:** `lib/services/audio_player_handler.dart:266-301`, `:169-173`.
- **Problema:** `just_audio` reproduce la misma canción a volumen 0 mientras suena el WebView, así que el audio se descarga dos veces. Si el usuario pausa el WebView, el player silencioso sigue y al terminar dispara `nextTrack()`. Hoy está inactivo por BUG-02, pero se activaría al arreglar solo ese bug.
- **Propuesta:** eliminarla junto con el handoff (MEJ-01).

#### BUG-17 · P2 · Móvil: el modo mezcla local salta varias veces y no funciona en segundo plano
- **Dónde:** `lib/providers/audio_provider.dart:483-498`.
- **Problema:** no hay crossfade, solo un `nextTrack()` antes de tiempo, llamado en cada tick de los últimos N segundos (puede saltar más de una vez). Además retorna sin hacer nada si suena `just_audio`.
- **Propuesta:** con MEJ-01, implementar el crossfade en el handler (dos `AudioPlayer` y rampa de volumen) o retirar la opción del modo local.

#### BUG-18 · P1 · Móvil: "Agregar playlist a la cola" en remoto reemplaza la cola de la PC
- **Dónde:** `lib/providers/audio_provider.dart:978-991`.
- **Problema:** no tiene rama remota: agrega a la copia local y envía `SYNC_QUEUE`, que reemplaza la cola de la PC sin avisar a nadie.
- **Propuesta:** en remoto, enviar `ADD_TO_QUEUE {tracks: [...]}` (la PC ya lo soporta).

#### BUG-19 · P1 · PC: un error de video reinicia la cola
- **Dónde:** `src/main/index.js:691-712`.
- **Problema:** tras quitar el video fallido, busca el índice de ese mismo video (ya eliminado, así que da −1), cae en el índice 0 y reproduce la primera canción. `currentTrackIndex` no se actualiza.
- **Propuesta:** guardar el índice antes de borrar, reproducir el que queda en esa posición (o avanzar con `avanzarEnCola`) y actualizar `currentTrackIndex`.

#### BUG-20 · P1 · PC: "Saltar silencio" no salta silencios
- **Dónde:** `src/renderer/src/components/Reproductor.jsx:127-134`, `:205-208`.
- **Problema:** salta los primeros 10 s de cada canción y, en los últimos 10 s, envía `MUSIC_ENDED` en cada tick del sondeo (cada 1 s). Corta canciones y puede saltar más de una. En el teléfono el mismo ajuste no hace nada.
- **Propuesta:** renombrarlo a "Recortar intro/final" con un único disparo por canción, o implementar detección real de silencio con Web Audio (requiere MEJ-14).
- **Confirmado (2026-11-28):** con un video de 19 s, saltó al segundo 10 y envió `MUSIC_ENDED` en ese mismo momento: la canción no llegó a sonar.

#### BUG-21 · P2 · Ambos: ecualizador y calidad de audio sin efecto
- **Dónde:** se guardan y sincronizan (`lib/providers/audio_provider.dart:813-871`, `src/main/index.js:426-439`), pero ningún motor los aplica.
- **Propuesta:** teléfono: `AndroidEqualizer` de `just_audio` y elegir el stream según `audioQuality`. PC: depende de MEJ-14 (Web Audio con `BiquadFilter`). Mientras tanto, ocultar los controles para no confundir.

#### BUG-22 · P1 · PC: sin instancia única
- **Dónde:** `src/main/index.js:285-313`.
- **Problema:** una segunda instancia intenta abrir 47777/47778. El `WebSocketServer` no tiene handler de `error`, falla con `EADDRINUSE` y el proceso cae. Si falla el UDP, el socket se cierra sin avisar y el descubrimiento deja de funcionar.
- **Propuesta:** `app.requestSingleInstanceLock()` (enfocar la ventana existente), handlers de `error` y aviso en la UI si un puerto está ocupado.

#### BUG-23 · P1 · PC: el instalador de Windows no se genera
- **Dónde:** `mi-app-pc/build/icon.png`, `mi-app-pc/build_log_final.txt`.
- **Problema:** NSIS rechaza el icono (618×430, no cuadrado).
- **Propuesta:** icono cuadrado de 256×256 o más (`build/icon.ico` o PNG de 512×512) y descomentar `icon` / `installerIcon` en `electron-builder.yml`. Comparte la tarea de crear el logo cuadrado con FEAT-05.

#### BUG-24 · P2 · PC: autoplay y repetición no se guardan
- **Dónde:** `src/main/index.js:536-539` (`TOGGLE_AUTOPLAY_SUGERIDAS`), `:968-972` (`PC_TOGGLE_AUTOPLAY`), `:996-1000` (`PC_REPETICION`).
- **Propuesta:** llamar a `guardarPlaybackSettings()` en los tres sitios, o centralizarlo en un `setSettings()` que guarde y difunda.

#### BUG-25 · P2 · Ambos: la repetición cambiada en la PC no llega al teléfono
- **Dónde:** `src/main/index.js:998` envía `SYNC_SETTINGS`, que el teléfono no maneja.
- **Propuesta:** enviar `SYNC_ALL_SETTINGS` o, mejor, el `STATE_SNAPSHOT` de MEJ-18.

#### BUG-26 · P3 · PC: `TOGGLE_MAXIMIZE_APP` sin handler
- **Dónde:** `src/preload/index.js:8`.
- **Propuesta:** `ipcMain.on('TOGGLE_MAXIMIZE_APP', ...)` con `isMaximized() ? unmaximize() : maximize()`.

#### BUG-27 · P2 · PC: borrar la canción actual desde la PC no ajusta la reproducción
- **Dónde:** `src/main/index.js:912-920` (a diferencia de `REMOVE_FROM_QUEUE`, `:508-523`).
- **Propuesta:** una sola función `eliminarDeCola(idx)` usada por los dos caminos.

#### BUG-28 · P2 · PC: "Desconectar dispositivo" no reinicia el índice
- **Dónde:** `src/main/index.js:584-598`.
- **Problema:** vacía `currentQueue`, pero `currentTrackIndex` y `currentTrackUrl` conservan valores viejos.
- **Propuesta:** reutilizar la lógica de `PC_LIMPIAR_COLA`.

#### BUG-29 · P2 · Ambos: IP anunciada por heurística
- **Dónde:** `src/main/index.js:110-127`. `lib/services/discovery_service.dart:36-40`.
- **Problema:** `getLocalIP()` solo descarta `192.168.56.*`. Con VPN, Hyper-V, WSL o varias tarjetas de red puede anunciar una IP inalcanzable.
- **Propuesta:** en el teléfono, usar `datagram.address` (la IP desde la que respondió la PC) en lugar de `data['ip']`.

#### BUG-30 · P3 · Ambos: mensajes que nadie maneja
- **Problema:** la PC envía `NOW_PLAYING` y `MUSIC_PLAY` al teléfono y este no los usa. El handler de `MUSIC_ENDED` del teléfono nunca se ejecuta. Ver [PROTOCOLO.md](PROTOCOLO.md).
- **Propuesta:** borrarlos o reemplazarlos al hacer MEJ-18 / MEJ-22.

#### BUG-31 · P2 · Móvil: insignia "BG/NO-BG" visible
- **Dónde:** `lib/widgets/global_player.dart:405-424`.
- **Propuesta:** eliminarla o mostrarla solo con `kDebugMode`.

#### BUG-32 · P3 · Móvil: test roto
- **Dónde:** `mi_control_remoto/test/widget_test.dart` (es el test del contador de la plantilla).
- **Propuesta:** reemplazarlo por tests reales (MEJ-24).

#### BUG-33 · P1 · Repo: archivos de depuración versionados
- **Dónde:** `mi_control_remoto/out3.txt` (contiene una URL de googlevideo con una IP pública), `mi_control_remoto/android_log.txt`, `mi-app-pc/build_log.txt`, `mi-app-pc/build_log_final.txt`.
- **Propuesta:** `git rm --cached` y añadirlos a `.gitignore`. Si la IP preocupa, ten en cuenta que sigue en el historial de git.

#### BUG-34 · P3 · PC: AppUserModelId genérico
- **Dónde:** `src/main/index.js:220`.
- **Propuesta:** usar `com.andresberre23.playaudio` (el `appId` de `electron-builder.yml`) para que las notificaciones y la barra de tareas agrupen bien.

#### BUG-35 · P2 · Móvil: posible pista de audio doblada
- **Dónde:** `lib/services/audio_player_handler.dart:28-31`, `:57-60`.
- **Problema:** se elige `sortByBitrate().first` entre **todas** las pistas de audio. En videos con doblaje automático podría salir otro idioma (verificar).
- **Propuesta:** filtrar `audioTrack == null || audioTrack.audioIsDefault`, como hace `withHighestBitrate()` de `youtube_explode`.

#### BUG-36 · P1 · Móvil: varios reproductores a la vez en modo local (verificar)
- **Dónde:** overlay `GlobalPlayer` (`lib/main.dart`), `MiniPlayer` en `lib/screens/music_screen.dart:576-579` y `PlayerScreen`, que crea su propio `YoutubePlayerController` (`lib/screens/player_screen.dart:313`).
- **Problema:** en modo local se superponen dos mini reproductores y podría crearse un tercer WebView.
- **Propuesta:** un único reproductor (el overlay) para los dos modos. Borrar `MiniPlayer` y `PlayerScreen*` o dejarlos solo para remoto (ver MEJ-03).

#### BUG-37 · P2 · Ambos: reordenar en remoto queda desfasado una posición
- **Dónde:** `lib/providers/audio_provider.dart:1425-1430` (envía los índices de `ReorderableListView` sin el ajuste `newIndex -= 1`). `src/main/index.js:494-507` (tampoco lo aplica).
- **Propuesta:** aplicar el ajuste en el teléfono antes de enviar.

#### BUG-38 · P0 · PC: con el modo mezcla activo, la reproducción no arranca o se pausa sola
- **Encontrado:** en la prueba de la Fase 0 (2026-11-28). La PC tenía guardado `mixMode: true` y `skipSilence: true`. Tras `PLAY_PLAYLIST_FROM_REMOTE` la barra mostraba la canción, pero no sonaba hasta pulsar play. Al elegir otra canción en pausa, sonó un instante y volvió a quedar en pausa.
- **Dónde:** `src/main/index.js` (`reproducirEnPC`), `src/renderer/src/App.jsx` (listeners de IPC y prop `onProgreso`), efecto "Play / Pause" de `src/renderer/src/components/Reproductor.jsx`.
- **Problema:**
  - Con mezcla activa, main envía `MUSIC_PLAY_WITH_CROSSFADE` en lugar de `MUSIC_PLAY`. `App.jsx` solo escucha `MUSIC_PLAY`, así que `isPlaying` sigue en `false`.
  - El efecto de play/pausa del `Reproductor` depende de `iniciarPolling`, que cambia en **cada** render de `App` (la prop `onProgreso` es una función nueva cada vez). El efecto se vuelve a ejecutar sin parar y, con `isPlaying=false`, llama a `pauseVideo()`.
- **Propuesta:** que `App.jsx` escuche también `MUSIC_PLAY_WITH_CROSSFADE` y haga `setIsPlaying(true)`, sin tocar `musicUrl` para no caer en BUG-08. Memorizar `onProgreso` con `useCallback`. A largo plazo, que el estado de reproducción viva en main (MEJ-18).
- **Arreglo (2026-11-28):** `App.jsx` escucha `MUSIC_PLAY_WITH_CROSSFADE` y pasa `setProgreso` / `setCurrentVideoId` directamente. En `Reproductor.jsx`, el efecto de play/pausa depende solo de `playing` (usa referencias a las funciones de sondeo), y `finalizarCrossfade` aplica la pausa que se haya pedido durante la transición.

#### BUG-39 · P0 · Móvil: YouTube responde 403 al audio de algunos videos
- **Encontrado:** en la prueba del 2026-11-28 en el teléfono (Honor LLY-NX3, Android 16). Con *Junior H – MIENTRAS DUERMES* (`HJ9Mzq_wYSc`) la app pasó a segundo plano y `just_audio` recibió 403 desde el byte 0 en todos los reintentos: la música dejó de sonar.
- **Reproducido desde la PC** con un script de `youtube_explode_dart` (3.0.5 y 3.1.0, misma red):
  - Cliente `android` (el de la app): los primeros 256 KB, 512 KB y 1 MB devuelven 206. A partir de ~1,5 MB, o pidiendo un rango que empiece en la mitad, devuelve **403**.
  - Clientes `androidVr` y `tv`: "unplayable". Cliente `ios`: 403 en el manifest.
  - Con `dQw4w9WgXcQ` todo responde 206 con cualquier cliente. Es una restricción de YouTube que varía según el video.
- **No lo causa la Fase 0:** el código anterior hacía las mismas peticiones (y ante el 403 entraba en el bucle infinito de BUG-05).
- **Hipótesis:** el patrón coincide con lo que la guía de PO Token de yt-dlp describe (sin token, algunos videos dan 403 tras ~1 MB).
- **Propuesta (investigar):** probar otros clientes o versiones cuando salgan, generar PO tokens, usar otro extractor, o replantear el motor de audio en segundo plano. Afecta directamente a MEJ-01.
- **Investigado (2026-11-28):**
  - Ningún cliente de `youtube_explode_dart` 3.1.0 descarga el audio completo de 3 de 4 videoclips probados.
  - El reproductor oficial de YouTube en un WebView, mantenido por `audio_service`, sí sonó 2 minutos seguidos en segundo plano con el video que falla.
  - **Decisión:** cambiar el motor del teléfono a ese WebView (ver [DECISION_MOTOR_AUDIO.md](DECISION_MOTOR_AUDIO.md)). Se cierra al implementar MEJ-01.

#### BUG-40 · P0 · Móvil: bucle de reconexión mientras la PC no aprueba el emparejamiento
- **Encontrado:** en la prueba del 2026-11-28. Al elegir la PC descubierta, el teléfono reconectaba cada ~0,6 s y la solicitud de emparejamiento se cerraba antes de poder aprobarla.
- **Causa:** 500 ms después de conectar, `_syncSettings()` pasa por `_executeWhenConnected`. Como el estado aún no es "conectado" (falta la aprobación), llama a `connect()`, que cierra el socket con la solicitud pendiente y abre otro, una y otra vez. Antes de BUG-01 ocurría lo mismo, pero contra el puerto 8080: la conexión buena se cerraba y no volvía. Por eso emparejar un teléfono nuevo solo funcionaba si se aprobaba en menos de 500 ms.
- **Arreglo:** `_executeWhenConnected` no reconecta si el socket está abierto (esperando aprobación) ni si `SocketService` ya está reintentando (`isReconnecting`). El comando se descarta; la PC envía su estado al aceptar.

#### BUG-41 · P1 · PC: tras cada crossfade se informa "pausado" y se deja de enviar el progreso
- **Encontrado:** al probar BUG-38 (2026-11-28), con el modo mezcla activo.
- **Dónde:** `finalizarCrossfade` y `hacerCallbacksPlayer` en `src/renderer/src/components/Reproductor.jsx`.
- **Problema:** `finalizarCrossfade` pausa el reproductor viejo y cambia cuál es el activo. El evento de pausa (`onStateChange` con estado 2) llega después y el manejador, compartido por los dos reproductores, lo atribuye al **nuevo**. Envía `MUSIC_PROGRESS` con `isPlaying: false` y llama a `detenerPolling()`. Resultado: el teléfono y la barra de la PC muestran "pausado" y dejan de avanzar aunque la canción nueva sigue sonando.
- **Propuesta:** en `onStateChange` ignorar los eventos de un reproductor que no sea el activo (comparar `e.target` con `getPlayerActivo()`).

---

## 2. Mejoras (qué hay que mejorar)

### Resumen

| ID | P | Área | Título | Estado |
|---|---|---|---|---|
| MEJ-01 | P0 | Móvil | Motor de audio único con la cola en el handler (base del segundo plano) | ✅ |
| MEJ-02 | P1 | Móvil | Dividir `AudioProvider` (1783 líneas) y crear una interfaz común local/remoto | ⬜ |
| MEJ-03 | P1 | Móvil | Unificar las pantallas duplicadas (`*_remote`) | ⬜ |
| MEJ-04 | P2 | Móvil | Evitar reconstruir toda la app en cada tick de posición | ⬜ |
| MEJ-05 | P1 | Móvil | Cachear el manifest y la URL del stream por `videoId` | ⏸️ |
| MEJ-06 | P1 | Móvil | Configurar `audio_session`: llamadas y desconexión de auriculares | 🧪 |
| MEJ-07 | P2 | Móvil | Quitar `just_audio_background`, la `MainActivity` sin uso y los comentarios obsoletos | 🔄 |
| MEJ-08 | P2 | Móvil | Sacar la navegación del provider (`navigatorKey` global) | ⬜ |
| MEJ-09 | P3 | Móvil | Guardar el historial en JSON (hoy se separa con `\|`) | ⬜ |
| MEJ-10 | P2 | Móvil | Reducir el consumo de cuota de YouTube Data API | ⬜ |
| MEJ-11 | P1 | Móvil | Guía y permiso para la optimización de batería del fabricante | 🧪 |
| MEJ-12 | P2 | Móvil | Configuración de release: applicationId, firma y OAuth | ⬜ |
| MEJ-13 | P3 | Móvil | Deprecaciones (`withOpacity`, `print`) y lints | ⬜ |
| MEJ-14 | P1 | PC | Motor de audio ligero (sin decodificar video mientras juegas) | ⏸️ |
| MEJ-15 | P1 | PC | Búsqueda y sugeridas sin depender de Invidious | ⬜ |
| MEJ-16 | P2 | PC | Sondeo de volumen de Windows cada 1 s | 🔄 |
| MEJ-17 | P2 | PC | Endurecer Electron (`webSecurity`, `sandbox`, validación) | ⬜ |
| MEJ-18 | P1 | Ambos | Un solo estado de reproducción en la PC (`STATE_SNAPSHOT`) | 🔄 |
| MEJ-19 | P2 | Ambos | `MUSIC_PROGRESS` con `videoId`, `author` e índice | ✅ |
| MEJ-20 | P2 | PC | Reglas del firewall de Windows en el instalador | ⬜ |
| MEJ-21 | P2 | PC | Dividir `src/main/index.js` (1008 líneas) en módulos | ⬜ |
| MEJ-22 | P1 | Ambos | Comandos explícitos (siguiente, anterior, reanudar, índice) | ✅ |
| MEJ-23 | P2 | Ambos | Versionar el protocolo | ✅ |
| MEJ-24 | P2 | Ambos | Tests automáticos de la lógica de cola | ⬜ |
| MEJ-25 | P3 | Repo | Limpieza: carpetas de skills duplicadas y READMEs de plantilla | ⬜ |

### Detalle

#### MEJ-01 · P0 · Móvil: motor de audio único
> **Actualizado (2026-11-28):** el motor será el reproductor oficial de YouTube en un WebView persistente, no `just_audio` (ver [DECISION_MOTOR_AUDIO.md](DECISION_MOTOR_AUDIO.md)). El resto de esta descripción sigue valiendo, cambiando "`just_audio`" por "WebView". Con ese cambio, BUG-05, BUG-35 y MEJ-05 (del proxy de `just_audio`) dejan de aplicar al motor.

Diseño completo en [ANALISIS.md §4](ANALISIS.md#4-diseño-propuesto-reproducción-en-segundo-plano-teléfono). Resumen: `AudioPlayerHandler` siempre suena. La cola, la repetición y siguiente/anterior viven en el handler (`queue`, `skipToQueueItem`). La UI observa `playbackState` y `mediaItem`. El WebView de video, si se usa, va siempre silenciado y sincronizado. Se eliminan el handoff de `didChangeAppLifecycleState` y la "preparación silenciosa". Cierra BUG-02, 03, 04, 15, 16 y 17. Cerrar con el checklist de la sección 4 del análisis.

#### MEJ-02 · P1 · Móvil: dividir `AudioProvider`
Separar en: `ConnectionController` (descubrimiento, socket, emparejamiento), `PlaybackController` como interfaz con dos implementaciones (`LocalPlayback` sobre el handler y `RemotePlayback` sobre el socket), `SearchService`, `SuggestionsService`, `HistoryRepository`, `SettingsRepository`, `LyricsController` y `RatingController`. Con la interfaz común, las pantallas no necesitan `if (isLocalMode)`.

#### MEJ-03 · P1 · Móvil: unificar pantallas duplicadas
`music_screen.dart` y `music_screen_remote.dart` solo se diferencian en el nombre de la clase y un `if`. `player_screen*` y `player_settings_screen*` son casi iguales. Con MEJ-02 queda una pantalla por función.

#### MEJ-04 · P2 · Móvil: rendimiento de la posición
Hoy cada tick del WebView o de `AudioService.position` hace `notifyListeners()` y reconstruye todo lo que escucha el provider. Usar un `StreamBuilder` o `ValueListenableBuilder` solo en la barra de progreso y en las letras, y `Selector` / `context.select` en el resto.

#### MEJ-05 · P1 · Móvil: caché del stream
`request()` pide el manifest (`audio_player_handler.dart:27`) y `_resilientStream` lo vuelve a pedir (`:56`) en **cada** petición de rango o seek. Cachear `videoId → (url, tamaño, caducidad)` y refrescar solo con 403 o al caducar. Reduce los 429.

#### MEJ-06 · P1 · Móvil: sesión de audio
`AudioSession.instance.configure(AudioSessionConfiguration.music())` en el arranque. Pausar con `becomingNoisyEventStream`. Manejar `interruptionEventStream` (llamadas, asistente, otras apps) según una preferencia: pausar o bajar el volumen.

#### MEJ-07 · P2 · Móvil: limpieza de dependencias
`just_audio_background` está en `pubspec.yaml`, pero se usa `audio_service` directamente (y pueden chocar). `MainActivity.kt` no se usa porque el manifest apunta a `AudioServiceActivity`: hacer que extienda `AudioServiceActivity` y usarla, o borrarla. Quitar comentarios como "CRÍTICO: debe ser igual al de JustAudioBackground".

#### MEJ-08 · P2 · Móvil: navegación fuera del provider
El provider hace `pushReplacement` / `pushAndRemoveUntil` con un `navigatorKey` global en 5 sitios. Que la UI escuche el estado de conexión y decida la pantalla.

#### MEJ-09 · P3 · Móvil: historial en JSON
`_guardarHistorial` une los campos con `|`. Un título con `|` se corrompe. Guardar una lista JSON con `TrackInfo.toJson()`.

#### MEJ-10 · P2 · Móvil: cuota de YouTube Data API
`getRecommendedVideos` hace hasta 3 `search.list` (100 unidades cada uno) en cada inicio. Cachear las recomendaciones (por ejemplo, 12 h) y obtener las búsquedas por artista con `youtube_explode` en lugar de la API oficial.

#### MEJ-11 · P1 · Móvil: optimización de batería
Pantalla o diálogo de ayuda (una sola vez) con instrucciones por fabricante (Huawei/Honor, Xiaomi, Samsung) para excluir la app. Opcional: `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`, revisando la política de Play Store.

#### MEJ-12 · P2 · Móvil: release
Cambiar `applicationId` (hoy `com.example.mi_control_remoto`), crear un keystore de release (hoy se firma con debug), registrar el SHA-1 de release en Google Cloud para Google Sign-In y subir la versión en `pubspec.yaml`.

#### MEJ-13 · P3 · Móvil: deprecaciones y lints
`Color.withOpacity` (deprecado, usar `withValues(alpha:)`), `print` en `discovery_service.dart` y `lyrics_service.dart`, y `catch (e) {}` vacíos en `audio_provider.dart`. Activar reglas como `avoid_print` y `empty_catches`.

#### MEJ-14 · P1 · PC: motor de audio ligero
Hoy suenan 2 iframes de YouTube ocultos (A/B) que decodifican video mientras juegas. Evaluar: obtener la URL de solo audio en main (por ejemplo con `youtubei.js`) y reproducir con `<audio>` + Web Audio API. Eso da crossfade real, ecualizador real (BUG-21), detección de silencio (BUG-20), normalización de volumen y menos uso de GPU y CPU. Mantener el iframe como respaldo si falla la extracción. Hay que tener presente el riesgo de términos de servicio ([ANALISIS.md §7](ANALISIS.md#7-riesgos-y-dependencias-externas)).

**Descartado por ahora (Fase 3, 2026-11-29):** la investigación de BUG-39 mostró que YouTube responde 403 a las URLs de audio extraídas fuera de su reproductor ([DECISION_MOTOR_AUDIO.md](DECISION_MOTOR_AUDIO.md)); el teléfono pasó por eso al reproductor oficial. En la PC se reduce el costo de otra forma: `backgroundThrottling: false` y ventana oculta en la bandeja mientras se juega. Revisar si cambia la extracción.

#### MEJ-15 · P1 · PC: búsqueda y sugeridas
Las búsquedas dependen de 6 instancias públicas de Invidious fijas en el código (`src/main/index.js:730-737`) que se caen o cierran su API. Las sugeridas son búsquedas "artista + music". Alternativas: `youtubei.js` en main (búsqueda, "a continuación", mix de radio), o delegar la búsqueda al teléfono cuando está conectado (ya lo hace con `youtube_explode`).

#### MEJ-16 · P2 · PC: sondeo de volumen
`getVolume()` + `getMuted()` se llaman cada segundo aunque no haya ningún teléfono conectado (`src/main/index.js:568-580`). En Windows, `loudness` ejecuta un programa auxiliar en cada llamada (verificar tras `npm install`). Sondear solo con clientes conectados, con un intervalo mayor, o usar un módulo nativo con eventos.

#### MEJ-17 · P2 · PC: endurecer Electron
`webSecurity: false` y `sandbox: false` (`src/main/index.js:189-195`), con contenido de terceros (iframes de YouTube) en la misma ventana. Activar `webSecurity` (las peticiones de red ya se hacen en main), quitar `webviewTag` si no se usa y validar el esquema de cada mensaje WS.

#### MEJ-18 · P1 · Ambos: un solo estado de reproducción
Hoy el estado está repartido entre main (`currentQueue`, `currentTrackIndex`), el renderer (`isPlaying`, `musicUrl`, `repeticion`) y la copia del teléfono. Mover todo a un módulo `player-state` en main, que difunda `STATE_SNAPSHOT` (ver [PROTOCOLO.md §4](PROTOCOLO.md#4-cambios-propuestos-al-protocolo-mej-18-mej-22-mej-23)). El renderer y el teléfono solo envían comandos.

#### MEJ-19 · P2 · Ambos: `MUSIC_PROGRESS` completo
Añadir `videoId`, `author` y `currentIndex`. Elimina la regex sobre el thumbnail (`lib/providers/audio_provider.dart:602-606`).

#### MEJ-20 · P2 · PC: firewall
Añadir reglas de entrada para UDP 47777 y TCP 47778 desde el instalador NSIS (`netsh advfirewall`, script `include` en `electron-builder.yml`). Mostrar una ayuda en la app si no llega ningún paquete de descubrimiento.

#### MEJ-21 · P2 · PC: dividir `index.js`
Módulos: `discovery.js`, `ws-server.js`, `pairing.js`, `queue.js`, `suggestions.js`, `settings-store.js`, `ipc.js` y `window.js`.

#### MEJ-22 · P1 · Ambos: comandos explícitos
`MUSIC_RESUME`, `MUSIC_NEXT`, `MUSIC_PREVIOUS`, `PLAY_INDEX`, `SET_REPEAT` y `SET_AUTOPLAY`. Hoy el teléfono emula siguiente/anterior con su copia de la cola y reanuda con `MUSIC_PLAY` + `#t=` (origen de BUG-08). Es requisito de FEAT-02.

#### MEJ-23 · P2 · Ambos: versión del protocolo
`protocolVersion` en `PAIR_REQUEST`. La PC avisa si el teléfono es incompatible ("actualiza la app").

#### MEJ-24 · P2 · Ambos: tests
Probar la lógica pura: cola de la PC (avanzar, repetir, borrar el actual, reordenar, error de video) con `node:test` o Vitest, y cola y repetición del handler del teléfono con `flutter_test`. Cubriría BUG-19, 27, 28 y 37.

#### MEJ-25 · P3 · Repo: limpieza
Las mismas skills están copiadas en `.agent/`, `.agents/` y `.windsurf/`, y en cada subproyecto. Los dos `README.md` son los de plantilla: escribir uno real con cómo compilar y ejecutar cada app.

---

## 3. Funciones nuevas (qué se puede agregar)

### Resumen

| ID | P | Área | Título | Estado |
|---|---|---|---|---|
| FEAT-01 | P1 | Ambos | Pasar la música del teléfono a la PC y viceversa (con cola y posición) | 🧪 |
| FEAT-02 | P1 | Móvil | Controlar la PC desde la notificación y la pantalla de bloqueo del teléfono | ✅ |
| FEAT-03 | P1 | PC | Atajos globales, icono en la bandeja e inicio con Windows | 🧪 |
| FEAT-04 | P1 | Ambos | Emparejamiento por código QR con token | 🧪 |
| FEAT-05 | P1 | Móvil | Splash animado del logo con HyperFrames | ✅ |
| FEAT-06 | P2 | Móvil | Temporizador de apagado | ⬜ |
| FEAT-07 | P2 | Ambos | Playlists y favoritos propios (sin cuenta de Google) | ⬜ |
| FEAT-08 | P2 | Móvil | Calidad automática según WiFi o datos móviles | ⬜ |
| FEAT-09 | P2 | PC | Letras sincronizadas en la PC | ⬜ |
| FEAT-10 | P2 | PC | Integración con los controles multimedia de Windows y aviso al cambiar de canción | ⬜ |
| FEAT-11 | P2 | PC | Actualización automática de la app de PC | ⬜ |
| FEAT-12 | P2 | Ambos | Restaurar la sesión: última cola y posición al abrir | ⬜ |
| FEAT-13 | P3 | PC | Mini ventana flotante "siempre encima" | ⬜ |
| FEAT-14 | P3 | PC | Discord Rich Presence ("Escuchando…") | ⬜ |
| FEAT-15 | P3 | Ambos | Cola colaborativa con varios teléfonos | ⬜ |
| FEAT-16 | P3 | Móvil | Widget de pantalla de inicio y Android Auto | ⬜ |
| FEAT-17 | P3 | PC | Bajar la música automáticamente con el chat de voz | ⬜ |

### Detalle

#### FEAT-01 · P1 · Ambos: pasar la música entre teléfono y PC
Botón "Enviar a PC" en el reproductor del teléfono: manda la cola, el índice y la posición (`TRANSFER_SESSION`), pausa el teléfono y cambia a modo remoto sin pasar por Home. Botón "Traer al teléfono": pide el estado a la PC, la pausa y sigue en local desde la misma posición. Requiere MEJ-01, MEJ-02 y MEJ-18.

#### FEAT-02 · P1 · Móvil: control de la PC desde la notificación
En modo remoto, el `AudioHandler` publica en la notificación lo que suena en la PC y sus botones envían comandos WS. Permite controlar sin abrir la app mientras juegas y mantiene vivo el WebSocket con el servicio en primer plano. Revisar el tipo de servicio en Android 14+. Requiere MEJ-22. Ver [ANALISIS.md §5](ANALISIS.md#5-diseño-propuesto-controlar-mientras-juegas).

#### FEAT-03 · P1 · PC: atajos globales, bandeja e inicio con Windows
`globalShortcut` para teclas multimedia y combinaciones configurables que funcionen dentro del juego. `Tray` con menú (play/pausa, siguiente, anterior, mostrar, salir). Cerrar la ventana la oculta en la bandeja. `app.setLoginItemSettings` para iniciar con Windows (opcional, minimizada).

#### FEAT-04 · P1 · Ambos: emparejamiento por QR
La PC muestra un QR con `ws://ip:puerto` y un código de un solo uso. El teléfono lo escanea, se conecta y recibe un token persistente. Resuelve el descubrimiento fallido (BUG-29, firewall) y la confianza por nombre (BUG-10). El descubrimiento UDP queda como opción automática.

#### FEAT-05 · P1 · Móvil: splash animado con HyperFrames
Plan completo en [ANALISIS.md §6](ANALISIS.md#6-plan-splash-animado-con-hyperframes). Pasos: logo cuadrado, composición HTML/GSAP en `branding/splash/`, render a MP4 con fondo `#0F0F1A`, splash nativo con el primer fotograma y `SplashScreen` en Flutter con `video_player` mientras se inicializa la app.

#### FEAT-06 · P2 · Móvil: temporizador de apagado
Pausar tras N minutos o al terminar la canción actual, con un fundido de volumen. Funciona en local y en remoto (pausa la PC).

#### FEAT-07 · P2 · Ambos: playlists y favoritos propios
Crear, renombrar y ordenar playlists guardadas en el dispositivo, importar playlists de YouTube y un botón de favorito que no dependa de iniciar sesión con Google. Se sincronizan con la PC al conectar.

#### FEAT-08 · P2 · Móvil: calidad según la red
Usar `connectivity_plus` para elegir el bitrate del stream (WiFi alto, datos bajo). Le da sentido real al ajuste `audioQuality` (BUG-21).

#### FEAT-09 · P2 · PC: letras sincronizadas
Reutilizar la lógica de LRCLIB del teléfono (`lib/services/lyrics_service.dart`) en main y mostrar un panel de letras en la PC. Opcional: enviarlas al teléfono para no buscarlas dos veces.

#### FEAT-10 · P2 · PC: controles multimedia de Windows
Que el panel multimedia de Windows (el del volumen y la barra de tareas) muestre carátula y título con controles. Aviso opcional y desactivable al cambiar de canción. Verificar si se consigue con `navigator.mediaSession` en el renderer o si hace falta un módulo nativo (el audio sale de un iframe de otro origen).

#### FEAT-11 · P2 · PC: actualización automática
`electron-updater` con publicación en GitHub Releases (hoy `publish: null`).

#### FEAT-12 · P2 · Ambos: restaurar sesión
Al abrir, recuperar la última cola, el índice y la posición (hoy el teléfono solo guarda `lastTrackInfo` y la PC pierde la cola al cerrarse).

#### FEAT-13 · P3 · PC: mini ventana "siempre encima"
Ventana pequeña y transparente con la canción actual y controles, para juegos en ventana o pantalla completa sin bordes. Los juegos en pantalla completa exclusiva la taparán.

#### FEAT-14 · P3 · PC: Discord Rich Presence
Mostrar "Escuchando: título – artista" en Discord. Desactivable.

#### FEAT-15 · P3 · Ambos: cola colaborativa
Varios teléfonos conectados: un anfitrión y varios invitados que pueden agregar a la cola y votar para saltar. Requiere BUG-09, BUG-10 y MEJ-18.

#### FEAT-16 · P3 · Móvil: widget y Android Auto
Widget de pantalla de inicio con controles. `audio_service` ya soporta `MediaBrowserService` para Android Auto (exponer cola y recientes).

#### FEAT-17 · P3 · PC: bajar la música con el chat de voz
Bajar automáticamente el volumen de la música cuando se detecta voz en el micrófono o el chat de voz, y restaurarlo después. Requiere investigación (Web Audio o API del sistema).
