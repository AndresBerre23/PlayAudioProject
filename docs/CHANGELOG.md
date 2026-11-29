# Registro de cambios

Cada entrada indica la fecha, la app afectada y el ID de [PENDIENTES.md](PENDIENTES.md) que resuelve. Lo más reciente va arriba.

Formato sugerido:

```
## AAAA-MM-DD
### Móvil | PC | Ambos | Docs
- [BUG-xx] Qué se cambió y por qué (archivos principales).
- Verificación: cómo se probó (dispositivo, pasos) o "sin verificar".
```

---

## 2026-11-29 · Fase 4: splash animado (FEAT-05)

### Branding (carpeta nueva `branding/splash/`)
- Animación con HyperFrames (`index.html`, HTML + GSAP, 1080×1080, 2,9 s): el logo se carga, pulsa con ondas y chispas, recibe un barrido de luz, sube, y un ecualizador se aplasta en una línea de luz de la que sale «PLAYAUDIO» letra a letra con el lema «TU MÚSICA · TU JUEGO». Fuentes de la app (Orbitron, Rajdhani) y GSAP en local, para que el render no dependa de internet.
- `render.mjs`: renderiza con FFmpeg instalado por npm (`ffmpeg-static`, `ffprobe-static`), sin instalar nada en Windows. `npm run render` deja `mi_control_remoto/assets/splash/splash.mp4` (H.264, 60 fps, 538 KB).
- `generar_assets.py`: logo cuadrado para el splash nativo (1152 px, logo al 52 %, dentro del círculo de Android 12) y para los iconos de la app.
- Telemetría de HyperFrames desactivada.

### Móvil
- `lib/widgets/splash_animado.dart`: capa encima de toda la app mientras arranca debajo. En cuanto Flutter pinta, muestra una **portada** (la misma imagen del splash nativo, en un cuadro de 288 dp en el mismo sitio) y quita el splash nativo; el video, cuyo primer fotograma es esa imagen, empieza debajo y la portada se retira a los 90 ms. Los bordes del video se funden con el fondo (el color decodificado varía un punto). Al final se funde con un leve acercamiento. Tocar lo salta; si el video no carga en 5 s, se quita igual. No pide el foco de audio (`mixWithOthers`), así no pausa la música de otras apps.
- `main.dart`: `FlutterNativeSplash.preserve` y precarga del video (`VideoSplash.precargar()`) al principio, en paralelo con el servicio de audio. Dependencia nueva `video_player`; `flutter_native_splash` pasa a `dependencies` (se usa en tiempo de ejecución).
- `MainActivity.kt`: en Android 12+ el splash nativo se quita sin el fundido del sistema (`setOnExitAnimationListener { it.remove() }`); ese fundido oscurecía la pantalla unos 300 ms a mitad del cambio.
- Splash nativo e iconos regenerados con el logo cuadrado (antes el logo de 618×430 salía recortado o pequeño).

### Verificación
- Fotogramas de la animación revisados con `hyperframes snapshot`; `hyperframes lint` sin errores. El fondo decodificado del MP4 es (16, 15, 24) frente a (15, 15, 26).
- Teléfono (Honor, Android 16), grabando la pantalla en el arranque en frío y midiendo fotograma a fotograma:
  - Primera versión: el fundido del sistema al quitar el splash nativo dejaba la pantalla casi negra ~300 ms, y el video ya había empezado sin verse. Se corrigió con la portada y quitando ese fundido.
  - Versión final: el brillo de la pantalla no cambia en todo el paso del splash nativo al animado, y el logo queda en la misma posición con 1 px de diferencia. La animación se ve completa y termina fundiéndose en la pantalla de inicio.
  - Tiempos (versión profile, como la final): Flutter pinta a los 2,0 s del toque (1,3 s son el arranque de Android y del motor de Flutter); el video ya está cargado para entonces. En la versión debug el logo quieto dura ~5 s, por la compilación JIT.
- `flutter analyze` sin problemas nuevos. En el teléfono quedó instalada la versión profile.
- Sin commit (los hace el usuario).

---

## 2026-11-29 · Fase 3: control mientras juegas

### PC
- [FEAT-03] Módulo nuevo `src/main/controles_sistema.js`: icono en la bandeja (clic = mostrar; menú con reproducir/pausar, siguiente, anterior, mostrar y salir; el tooltip muestra la canción) y atajos globales que funcionan dentro del juego: **Ctrl+Alt+P** reproducir/pausar, Ctrl+Alt+→/← siguiente/anterior, Ctrl+Alt+↑/↓ volumen. Las teclas multimedia del teclado son opcionales (ajuste «Teclas multimedia», apagado por defecto porque se las quita a otras apps).
- [FEAT-03] La X oculta la ventana en la bandeja y la música sigue (`backgroundThrottling: false`). Ajuste «Iniciar con Windows» (solo en la app instalada; arranca oculta con `--oculta`).
- [FEAT-01] Maneja `TRANSFER_SESSION`: reemplaza la cola y empieza en el segundo indicado sin crossfade (`Reproductor.jsx`: `start`/`startSeconds`).

### Móvil
- [FEAT-02] En modo remoto, la notificación y la pantalla de bloqueo muestran lo que suena en la PC y sus botones (play, pausa, siguiente, anterior, posición) la controlan (`YoutubeAudioHandler`: `mostrarEstadoPc`, `setRemoteCallback`, `salirModoRemoto`). El servicio solo arranca con la app abierta (regla de Android 16); cerrar la app desde recientes quita la notificación sin pausar la PC.
- [FEAT-01] Botón «Enviar a la PC» (icono de PC) en el reproductor local: conecta con la última PC, espera `PAIR_ACCEPTED`, envía la cola desde la canción actual con la posición y el teléfono deja de sonar. Si la PC no acepta en 25 s, todo sigue en el teléfono. Botón «Traer al teléfono» (icono de teléfono) en el reproductor remoto: pausa la PC, pasa a local y sigue en el mismo segundo.
- [MEJ-14] Descartado por ahora (ver PENDIENTES).

### Verificación
- PC con un teléfono simulado: con la ventana oculta sigue sonando (19 s → 29 s); Ctrl+Alt+P pausa y reanuda; `TRANSFER_SESSION` con `position: 60` empieza la canción nueva en el segundo 60.
- **Encontrado al probar:** `Ctrl+Alt+Space` (el atajo original) ya lo tenía otra app en esta PC y no se registraba; se cambió a Ctrl+Alt+P. Si algún atajo falla, la consola de la PC lo dice (`[Atajos] No se pudieron registrar`).
- Teléfono (Honor, Android 16): pausa, play y siguiente desde la sesión multimedia de Android controlan la PC, y la notificación cambia de canción al terminar el crossfade. «Traer al teléfono»: la PC se pausa en 0:55 y el teléfono sigue desde 0:55.
- **Sin probar en el teléfono:** «Enviar a la PC» (la parte de la PC sí está probada); el menú de la bandeja con clics reales; «Iniciar con Windows» (requiere la app instalada).
- Nota: la prueba dejó en «Reproducidas recientemente» del teléfono una entrada sin portada titulada `dQw4w9WgXcQ` (venía de la cola de prueba).
- Sin commit (los hace el usuario).

---

## 2026-11-29 · Fase 2 (cont.): estado único, versión de protocolo y QR

### PC
- [MEJ-18, parcial] `STATE_SNAPSHOT` con revisión reemplaza los cuatro mensajes de estado; todos los cambios de cola, sugeridas y ajustes pasan por él. Falta mover `isPlaying`/posición a main.
- [MEJ-19] `MUSIC_PROGRESS` con `videoId`, `author` y `currentIndex`. [MEJ-23] `PROTOCOL_VERSION = 2`.
- [FEAT-04] QR en el panel ESTADO (dependencia nueva `qrcode`) con código de un solo uso; token por dispositivo de confianza (los tokens no se envían al renderer).
- [BUG-30] Ya no se envían `SYNC_SETTINGS`, `SUGGESTIONS_UPDATE` ni `MUSIC_PLAY` sueltos al teléfono.

### Móvil
- Maneja `STATE_SNAPSHOT` (descarta revisiones viejas) con funciones comunes para cola, sugeridas y ajustes; sigue aceptando los mensajes antiguos.
- [MEJ-23] Envía `protocolVersion` y avisa si la PC es antigua. [BUG-14] Solo navega a la pantalla de música en el primer emparejamiento de la sesión.
- [FEAT-04] Pantalla «Escanear QR de la PC» (`escanear_qr_screen.dart`, dependencia nueva `mobile_scanner` **6.0.0**: la 7.x exige compileSdk 36 y un AGP más nuevo). `minSdk` sube de 21 a 23. Guarda el token que da la PC.

### Verificación
- PC con depurador y teléfonos simulados: con el código del QR entra al instante y recibe token, versión 2 y `STATE_SNAPSHOT`; con su token reconecta sin aviso; con token falso no entra; el código usado no sirve otra vez y se renueva; el panel dibuja el QR. Lint sin errores nuevos, build correcto. Lista de confianza restaurada.
- Teléfono: compila, el botón nuevo aparece y el escáner abre la cámara.
- **Sin probar:** escanear el QR real con el teléfono (hay que apuntar la cámara a la pantalla de la PC) y el aviso de versión antigua.
- Sin commit (los hace el usuario).

---

## 2026-11-29 · Fase 2: sincronización teléfono ↔ PC

### PC
- [BUG-41] Solo cuentan los eventos del reproductor activo: tras un crossfade ya no se informa "pausado".
- [BUG-08] El marcador para forzar recarga es `#n=` (no se confunde con el segundo de inicio `#t=`).
- [BUG-19] Un video con error se quita y se sigue con el siguiente (respetando sugeridas; con "repetir una" no se reintenta el fallido).
- [BUG-11] `normalizarRepeticion`: `off`→`none`, `list`→`all`, también al cargar los ajustes guardados.
- [BUG-24, BUG-25] Autoplay y repetición se guardan; la repetición llega al teléfono con `SYNC_ALL_SETTINGS`.
- [MEJ-22] Nuevos `MUSIC_NEXT`, `MUSIC_PREVIOUS`, `MUSIC_RESUME` (con listener `onMusicResume` en el preload). `PC_SIGUIENTE`/`PC_ANTERIOR` usan las mismas funciones y respetan el crossfade.
- [BUG-10] Confianza por `deviceId`; las entradas antiguas por nombre solo valen para apps que no envían id.
- [BUG-30, parcial] `avanzarEnCola` ya no envía `MUSIC_PLAY` al teléfono.

### Móvil
- [BUG-10] `deviceId` aleatorio persistente y el modelo del teléfono como nombre (`modeloDispositivo` en `MainActivity.kt`); un solo `PAIR_REQUEST` por conexión.
- [BUG-12] Al conectar ya no envía sus ajustes: la PC es la fuente de verdad.
- [BUG-11] Envía la repetición como `none`/`all`/`single`. [BUG-13] Duración en segundos. [BUG-18] Agregar una playlist en remoto usa `ADD_TO_QUEUE`. [BUG-37] Ajuste del índice al reordenar. [BUG-29] El descubrimiento usa la IP de origen del paquete.
- [MEJ-22] En remoto, siguiente/anterior/reanudar envían los comandos nuevos.

### Verificación
- PC (app en ejecución + teléfonos simulados): un teléfono con el mismo nombre y otro id no entra solo; el de confianza entra aunque cambie de nombre; pausa → reanudar continúa en el mismo segundo; siguiente y anterior con crossfade terminan "sonando"; `list` se guarda como `all`. Lint sin errores nuevos, build correcto. Lista de confianza y ajustes restaurados.
- Teléfono real: con su `deviceId` en la lista de confianza se emparejó solo y mostró el volumen de la PC.
- **Sin probar:** siguiente/anterior/reanudar desde la UI del teléfono, reordenar, agregar playlist, error de video real, descubrimiento con VPN.
- **Ojo al compilar el teléfono:** `flutter build apk` vuelve a reutilizar el kernel viejo tras cada cambio. Antes de compilar: borrar `.dart_tool/flutter_build` y `build/app/intermediates/flutter`.
- Pendiente de la fase: MEJ-18 (estado único `STATE_SNAPSHOT`), MEJ-23 (versión de protocolo), FEAT-04 (QR + token).
- Sin commit (los hace el usuario).

---

## 2026-11-29 · Fase 1: motor de audio WebView en el teléfono

### Móvil
- [MEJ-01, BUG-39] Nuevo motor del modo local: reproductor oficial de YouTube en un WebView persistente (`motor_youtube.dart`, capa en la raíz de la app) controlado por `YoutubeAudioHandler` (`audio_service`). Se eliminaron `audio_player_handler.dart`, `just_audio` y `just_audio_background`.
- [BUG-02, BUG-04, BUG-16] Un solo motor: sin cambio de motor al minimizar ni "preparación silenciosa". El provider refleja `playbackState` y el progreso del handler.
- [BUG-03] Play/pausa y anterior/siguiente del reproductor global pasan por el provider.
- [BUG-17] El modo mezcla no aplica al modo local; al terminar una canción se avanza (o se pausa si no hay más).
- [BUG-15] Cerrar desde recientes detiene la música (limitación del WebView, ver DECISION_MOTOR_AUDIO.md).
- [BUG-31, BUG-36] Sin insignia BG/NO-BG; se eliminó `player_screen.dart` y el `MiniPlayer` del modo local.
- [MEJ-06] Pausa al desconectar auriculares (receptor nativo en `MainActivity.kt`, sin pedir foco de audio). [MEJ-11] Aviso de batería la primera vez y en Ajustes del reproductor.
- Errores de video (no incrustable, etc.): salta a la siguiente; tras 3 seguidos, pausa.
- `global_player.dart` y `motor_youtube.dart` pasaron por `dart format`.
- **Ojo al compilar:** `flutter build apk` reutilizó un kernel viejo (`.dart_tool/flutter_build/*/app.dill` del 28/11) y las primeras pruebas corrieron código antiguo. Se resolvió con `flutter clean`.
- Verificación en el teléfono (Honor, Android 16): suena *MIENTRAS DUERMES* (video bloqueado con la descarga directa); con la app en segundo plano sigue sonando 90 s+ (`state:started`, sin `AudioHardening`); pausa, play y siguiente desde los controles del sistema funcionan; al terminar una canción avanza sola en segundo plano; la UI se sincroniza al volver; el video de fondo se ve detrás del reproductor.
- **Sin probar:** pantalla bloqueada larga, desconexión de auriculares, llamadas, aviso de batería, botón "anterior" de la UI, consumo de batería.
- Sin commit (los hace el usuario).

---

## 2026-11-28 · Investigación de BUG-39 (motor de audio del teléfono)

### Docs
- Nuevo [DECISION_MOTOR_AUDIO.md](DECISION_MOTOR_AUDIO.md) y carpeta [prototipos/](prototipos/README.md).
- `youtube_explode_dart` 3.1.0: ningún cliente (`androidSdkless`, `android`, `androidVr`, `ios`, `safari`, `mweb`, `tvSimplyEmbedded`) descarga el audio completo de 3 de 4 videoclips probados. Solo funciona el primer ~1 MB.
- Prototipo con el reproductor oficial de YouTube en WebView + `audio_service`, en el teléfono: el video que falla sonó 2 minutos seguidos en segundo plano, sin silenciarse.
- Hallazgo: si el servicio en primer plano se detiene y se reinicia con la app en el fondo, Android 16 silencia el audio. El servicio debe mantenerse desde que empieza a sonar.
- **Decisión:** el motor de MEJ-01 será ese WebView. Pendiente comprobar pantalla bloqueada, controles de la notificación, avance automático, llamadas y batería.
- Se instaló en el teléfono la app de prueba "Prueba WebView Audio" (`com.claude.prueba.prueba_webview_audio`). Se puede desinstalar cuando ya no se necesite.

---

## 2026-11-28 · BUG-38 (modo mezcla en la PC)

### PC
- [BUG-38] Con el modo mezcla activo, la música arranca sola y ya no se pausa sin motivo.
  - `App.jsx` escucha `MUSIC_PLAY_WITH_CROSSFADE` y marca que suena, sin tocar `musicUrl` para no caer en BUG-08.
  - `App.jsx` pasa `setProgreso` y `setCurrentVideoId` directamente en lugar de funciones nuevas en cada render.
  - En `Reproductor.jsx`, el efecto de play/pausa depende solo de `playing`. Antes se volvía a ejecutar con cada render y cada cambio de cola, y pausaba o reanudaba el video sin que nadie lo pidiera.
  - Como durante un crossfade ese efecto no actúa, al terminar la transición se aplica la pausa que se haya pedido mientras duraba.
- Verificación:
  - ESLint: ningún error nuevo (`Reproductor.jsx` 31 → 31, todos anteriores; `App.jsx` 1 → 0). `npm run build` correcto.
  - Prueba con la app en ejecución, los ajustes reales (`mixMode: true`, 15 s, `skipSilence: true`) y un teléfono simulado (de confianza solo durante la prueba; la lista se restauró vacía):
    - A: la cola arrancó sola y sonó más de 70 s sin pausarse.
    - B: estando en pausa se eligió otra canción; sonó de forma continua (15 → 47 s).
    - C: pausa en mitad de un crossfade; al terminar quedó en pausa. Se confirmó con `GET_CURRENT_STATE`: tiempo fijo en 14,9 s.
- Nuevo **BUG-41** (anterior): tras cada crossfade, el evento de pausa del reproductor viejo se atribuye al nuevo. El teléfono ve "pausado" y el progreso deja de enviarse aunque la música sigue.
- Nota: la ventana de la PC dejó de repintarse tras restaurarla desde minimizada con la API de Windows durante la prueba, aunque la app seguía funcionando. No se investigó; si se repite al minimizar y restaurar a mano, hay que anotarlo.

---

## 2026-11-28 · Pruebas de la Fase 0

### PC (app en ejecución, con un teléfono simulado por WebSocket y clics reales en la interfaz)
- [BUG-09 / BUG-10 parcial] Emparejamiento correcto:
  - Con dos `PAIR_REQUEST` seguidos aparece **un solo** aviso en la PC, con el primer nombre.
  - El pedido hecho antes de ser aceptado se ignora, y al aceptar llegan `PAIR_ACCEPTED`, `SYNC_ALL_SETTINGS`, `QUEUE_AND_SUGGESTIONS_UPDATE` y `STATE_CHANGED`.
  - Se usó "Conceder una vez", así que no quedó ningún dispositivo de confianza guardado.
- [BUG-06] ✅ Play y pausa desde la barra de la PC funcionan. Al dar play, el teléfono recibe `MUSIC_PROGRESS` "sonando". La pausa no se comprobó del lado del teléfono porque el simulado ya se había desconectado.
- [BUG-07] ✅ Con el teléfono desconectado, la barra mantiene la canción y el panel muestra la cola (2) con el botón "Limpiar".
- Nuevo **BUG-38** (anterior a la Fase 0): con el modo mezcla activo, la reproducción no arranca sola y se pausa al cambiar de canción. También se confirmaron BUG-11 (la PC guardó `repeatMode: "off"`) y BUG-20 ("saltar silencio" terminó un video de 19 s en el segundo 10).

### Móvil (versión de depuración instalada en el teléfono por USB, conservando los datos)
- La app tenía guardada una IP de otra red (`192.168.0.118`). El descubrimiento encontró la PC (`Legion-Ndy`, `192.168.110.136`) y la conexión usó el puerto correcto (47778).
- Nuevo **BUG-40**: mientras se espera la aprobación en la PC, el teléfono reconectaba cada ~0,6 s. Es un fallo anterior que el arreglo del puerto (BUG-01) hizo visible.
  - **Corregido:** `_executeWhenConnected` ya no reconecta con el socket abierto ni con una reconexión en curso. `SocketService` expone `isReconnecting`. Archivos: `audio_provider.dart`, `socket_service.dart`.
  - `flutter analyze` sin avisos nuevos. **Probado en el teléfono:** con el APK corregido hubo un solo intento de conexión, la aprobación en la PC tardó varios segundos y el emparejamiento se completó. El teléfono mostró "Música Remota" con la canción y el volumen de la PC, enviados al aprobar.
- [BUG-01] ✅ Al abrir, la app se conectó sola con la IP y el puerto guardados (`192.168.110.136:47778`, guardado ya por el código nuevo).
- [BUG-05] Confirmado en el teléfono: ante errores, el proxy reintenta con esperas de 1, 2 y 4 s y límite, en lugar del bucle infinito.
- Nuevo **BUG-39**: YouTube responde 403 al audio de algunos videos (cliente `android` de `youtube_explode_dart` 3.0.5 y 3.1.0), y por eso en segundo plano no suenan. Reproducido desde la PC; no lo causa la Fase 0.

---

## 2026-11-28 · Fase 0

### Móvil
- [BUG-01] La conexión usa el puerto real de la PC (`47778`, constante `kPcDefaultPort` en `socket_service.dart`) en la autoconexión al abrir, la IP manual y `_executeWhenConnected`. Se guarda también el puerto (`last_port`). El campo de IP manual acepta `ip` o `ip:puerto` (`connectFromInput`). Archivos: `audio_provider.dart`, `socket_service.dart`, `home_screen.dart`, `settings_screen.dart`.
- [BUG-05] Nueva implementación de `UncrashableYtStreamAudioSource` (`audio_player_handler.dart`):
  - Como máximo 5 fallos seguidos sin avanzar, con esperas de 1, 2, 4 y 8 s. Después el stream termina con error en lugar de reintentar para siempre.
  - Un 416 se trata como fin del archivo y nunca se entregan más bytes de los prometidos.
  - Se corrigió un desfase de un byte: `just_audio` pasa `end` como posición **exclusiva** y el código lo trataba como inclusiva. Con eso pedía un byte de más y acababa en el 416 del bucle infinito.
- [BUG-35] Se elige la pista de audio original (`audioIsDefault`) y, al renovar la URL tras un 403, se mantiene el mismo formato.
- [MEJ-05, parcial] El manifest se pide una vez por canción y se reutiliza en cada seek. Antes se pedía dos veces por cada petición de rango. Falta la caché entre canciones.
- Verificación: `flutter analyze` sin errores ni avisos nuevos en los archivos tocados (solo los que ya existían). **Sin probar en el teléfono.**

### PC
- [BUG-06] Play/pausa funciona: `App.jsx` cambia `isPlaying` directamente y el teléfono se entera por `MUSIC_PROGRESS`. Se eliminaron el canal `PC_TOGGLE_PLAY` (main) y `pcAlternarReproduccion` (preload), que no llegaban a ningún sitio.
- [BUG-07] La cola y la canción actual salen siempre de la cola de main (`appStatus.queue` y `currentTrackIndex`). Se eliminó `colaLocal`. La canción actual se busca por `videoId`. Cambios de comportamiento:
  - Pulsar una canción en el panel de cola ahora pasa por main (actualiza el índice y avisa al teléfono).
  - Aparece el botón "limpiar cola" del panel, que existía pero nunca se conectaba.
- [BUG-09] El servidor WebSocket ignora todo comando que no sea `PAIR_REQUEST` mientras el socket no esté emparejado. Las difusiones solo llegan a sockets emparejados. Al aceptar el emparejamiento (`aceptarEmparejamiento`), la PC envía ajustes, cola y sugeridas, progreso y volumen, porque los pedidos previos del teléfono ahora se descartan. Se añadió un listener de `error` por cliente, para que un frame inválido no tumbe el proceso main.
- [BUG-10, parcial] La PC ignora el segundo `PAIR_REQUEST` de un socket ya emparejado o con una solicitud pendiente: ya no abre dos modales. Falta la identificación por `deviceId` y token.
- [BUG-22] Instancia única (`requestSingleInstanceLock`): una segunda instancia se cierra y trae al frente la ventana abierta. Los servidores UDP y WS se crean en `iniciarServidores()` solo en la instancia principal, y si un puerto está ocupado se muestra un aviso en lugar de cerrarse.
- [MEJ-16, parcial] El sondeo de volumen de Windows solo corre mientras haya teléfonos emparejados.
- [BUG-23] Iconos cuadrados generados desde el logo: `build/icon.png` y `resources/icon.png` (512×512), y `build/icon.ico` (16 a 256 px). `electron-builder.yml` los usa para la app, el instalador y el desinstalador.
- Verificación:
  - `npm ci`, `npm run build` y `electron-builder --win` correctos. Se generó `dist/PlayAudio-Setup-1.0.0.exe` y el `.exe` lleva el icono nuevo.
  - ESLint: ningún error nuevo. Queda uno anterior (`event` sin usar en `PC_LIMPIAR_COLA`); antes había tres.
  - Prueba en ejecución: el descubrimiento UDP responde, un cliente sin emparejar no recibe ningún mensaje y sus comandos se ignoran, el JSON inválido no rompe nada, y una segunda instancia se cierra sola con código 0 sin afectar a la primera.
  - **Sin probar:** la UI (play/pausa, cola), el emparejamiento real con el teléfono y el aviso de puerto ocupado.

### Repo
- [BUG-33] `out3.txt`, `android_log.txt`, `build_log.txt` y `build_log_final.txt` dejan de estar versionados (`git rm --cached`; siguen en disco) y se añadieron a los `.gitignore`. La URL con la IP pública **sigue en el historial de git**.

### Docs
- Nuevo estado 🧪 (hecho en código, falta probar en el dispositivo). [PROTOCOLO.md](PROTOCOLO.md) actualizado: comandos solo con socket emparejado, estado enviado al aceptar el emparejamiento y eliminación de `PC_TOGGLE_PLAY`.

---

## 2026-11-28 · Análisis inicial

### Docs
- Análisis inicial de `mi_control_remoto` (Flutter) y `mi-app-pc` (Electron) sobre el commit `89e3833`, rama `DEV`.
- Creados `docs/README.md`, `docs/ANALISIS.md`, `docs/PROTOCOLO.md`, `docs/PENDIENTES.md` y este archivo.
- Registrados 37 bugs, 25 mejoras y 17 funciones nuevas, con prioridad y un orden de trabajo sugerido.
- **Sin cambios de código.** No se ejecutó ninguna app; los puntos marcados "verificar" salen de leer el código.
