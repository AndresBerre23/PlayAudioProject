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
