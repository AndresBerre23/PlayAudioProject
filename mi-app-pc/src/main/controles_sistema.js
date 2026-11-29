// Controles para usar PlayAudio mientras se juega (FEAT-03): icono en la bandeja
// del sistema y atajos de teclado globales, que funcionan aunque el juego tenga
// el foco.
import { Tray, Menu, globalShortcut, nativeImage } from 'electron'

let bandeja = null
let acciones = null

// Atajos que siempre se intentan registrar
const ATAJOS_FIJOS = {
  'Control+Alt+P': 'alternar',
  'Control+Alt+Right': 'siguiente',
  'Control+Alt+Left': 'anterior',
  'Control+Alt+Up': 'subirVolumen',
  'Control+Alt+Down': 'bajarVolumen'
}

// Teclas multimedia del teclado: opcionales, porque registrarlas se las quita a
// otras apps (por ejemplo Spotify) mientras PlayAudio esta abierto.
const TECLAS_MULTIMEDIA = {
  MediaPlayPause: 'alternar',
  MediaNextTrack: 'siguiente',
  MediaPreviousTrack: 'anterior'
}

/**
 * @param {object} opciones
 * @param {string} opciones.icono ruta del icono
 * @param {object} opciones.acciones { alternar, siguiente, anterior, subirVolumen, bajarVolumen, mostrar, salir }
 * @param {boolean} opciones.teclasMultimedia registrar tambien las teclas multimedia
 */
export function iniciarControlesSistema({ icono, acciones: nuevasAcciones, teclasMultimedia }) {
  acciones = nuevasAcciones
  crearBandeja(icono)
  registrarAtajos(teclasMultimedia)
}

function crearBandeja(icono) {
  if (bandeja) return
  const imagen = nativeImage.createFromPath(icono).resize({ width: 16, height: 16 })
  bandeja = new Tray(imagen)
  bandeja.setToolTip('PlayAudio')
  bandeja.on('click', () => acciones.mostrar())
  bandeja.setContextMenu(
    Menu.buildFromTemplate([
      { label: 'Reproducir / Pausar   (Ctrl+Alt+P)', click: () => acciones.alternar() },
      { label: 'Siguiente   (Ctrl+Alt+→)', click: () => acciones.siguiente() },
      { label: 'Anterior   (Ctrl+Alt+←)', click: () => acciones.anterior() },
      { type: 'separator' },
      { label: 'Mostrar PlayAudio', click: () => acciones.mostrar() },
      { label: 'Salir', click: () => acciones.salir() }
    ])
  )
}

/** Vuelve a registrar los atajos (por ejemplo al cambiar la opcion de teclas multimedia). */
export function registrarAtajos(teclasMultimedia) {
  globalShortcut.unregisterAll()
  const atajos = teclasMultimedia ? { ...ATAJOS_FIJOS, ...TECLAS_MULTIMEDIA } : ATAJOS_FIJOS
  const fallidos = []
  for (const [tecla, accion] of Object.entries(atajos)) {
    // register devuelve false si otra app ya tiene ese atajo
    if (!globalShortcut.register(tecla, () => acciones?.[accion]?.())) fallidos.push(tecla)
  }
  if (fallidos.length) console.warn(`[Atajos] No se pudieron registrar: ${fallidos.join(', ')}`)
  return fallidos
}

/** Muestra la cancion actual al pasar el raton por el icono de la bandeja. */
export function actualizarCancionEnBandeja(titulo) {
  if (!bandeja) return
  const texto = titulo ? `PlayAudio: ${titulo}` : 'PlayAudio'
  // Windows limita el tooltip a 127 caracteres
  bandeja.setToolTip(texto.length > 127 ? texto.slice(0, 124) + '...' : texto)
}

export function cerrarControlesSistema() {
  globalShortcut.unregisterAll()
  bandeja?.destroy()
  bandeja = null
}
