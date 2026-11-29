import { app, BrowserWindow, ipcMain, protocol, net, dialog } from 'electron'
import { join } from 'path'
import { electronApp, optimizer, is } from '@electron-toolkit/utils'
import icon from '../../resources/icon.png?asset'
import { WebSocketServer } from 'ws'
import loudness from 'loudness'
import os from 'os'
import dgram from 'dgram'
import fs from 'fs'
import path from 'path'
import http from 'http'
import crypto from 'crypto'
import {
  iniciarControlesSistema,
  registrarAtajos,
  actualizarCancionEnBandeja,
  cerrarControlesSistema
} from './controles_sistema'



// --- VARIABLES GLOBALES ---
let mainWindow
let trustedDevices = []
let currentQueue = []
let suggestedTracks = []
let currentTrackUrl = ''
let currentTrackIndex = -1
let esBuscandoSugeridas = false
let autoplaySugeridaActivo = false
let playbackSettings = { 
  repeatMode: 'none', 
  autoplay: false,
  audioQuality: 1,
  skipSilence: false,
  mixMode: false,
  mixTransitionDuration: 5,
  equalizerBands: [0,0,0,0,0,0,0,0,0,0],
  // FEAT-03: teclas multimedia globales e inicio con Windows
  teclasMultimedia: true,
  iniciarConWindows: false
}

// Cerrar la ventana la oculta en la bandeja; solo "Salir" cierra la app
let saliendo = false
// Arranque automatico con Windows: empieza oculta en la bandeja
const iniciarOculta = process.argv.includes('--oculta')
let TRUSTED_FILE = ''
let SETTINGS_FILE = '' // Archivo para guardar playbackSettings

// --- CONFIGURACION APP ---
app.commandLine.appendSwitch('autoplay-policy', 'no-user-gesture-required')

protocol.registerSchemesAsPrivileged([
  {
    scheme: 'app',
    privileges: {
      standard: true,
      secure: true,
      supportFetchAPI: true,
      corsEnabled: true,
      stream: true
    }
  }
])

// --- HELPERS ---

function inicializarRutas() {
  try {
    TRUSTED_FILE = join(app.getPath('userData'), 'trusted_devices.json')
    SETTINGS_FILE = join(app.getPath('userData'), 'playback_settings.json')
  } catch (e) {
    console.error(`[PATHS] Error obteniendo ruta userData: ${e.message}`)
  }
}

// El teléfono usaba off/list/single; la PC, none/all/single (BUG-11)
function normalizarRepeticion(modo) {
  if (modo === 'off') return 'none'
  if (modo === 'list') return 'all'
  return modo === 'all' || modo === 'single' ? modo : 'none'
}

function cargarPlaybackSettings() {
  if (!SETTINGS_FILE) inicializarRutas()
  try {
    if (fs.existsSync(SETTINGS_FILE)) {
      const data = JSON.parse(fs.readFileSync(SETTINGS_FILE, 'utf-8'))
      // Fusionar para evitar que configuraciones faltantes rompan el objeto
      playbackSettings = { ...playbackSettings, ...data }
      playbackSettings.repeatMode = normalizarRepeticion(playbackSettings.repeatMode)
      autoplaySugeridaActivo = playbackSettings.autoplay || false
    }
  } catch (e) {
    console.error(`[SETTINGS] Error cargando configuraciones: ${e.message}`)
  }
}

function guardarPlaybackSettings() {
  if (!SETTINGS_FILE) inicializarRutas()
  try {
    // Sincronizar campo global con el objeto antes de guardar
    playbackSettings.autoplay = autoplaySugeridaActivo
    fs.writeFileSync(SETTINGS_FILE, JSON.stringify(playbackSettings, null, 2), 'utf-8')
  } catch (e) {
    console.error(`[SETTINGS] Error guardando configuraciones: ${e.message}`)
  }
}

function cargarDispositivosConfianza() {
  if (!TRUSTED_FILE) inicializarRutas()
  try {
    if (fs.existsSync(TRUSTED_FILE)) {
      const data = JSON.parse(fs.readFileSync(TRUSTED_FILE, 'utf-8'))
      return data
    }
  } catch (e) {
    console.error(`[TRUST] Error cargando: ${e.message}`)
  }
  return []
}

function guardarDispositivosConfianza(lista) {
  if (!TRUSTED_FILE) inicializarRutas()
  try {
    fs.writeFileSync(TRUSTED_FILE, JSON.stringify(lista, null, 2), 'utf-8')
  } catch (e) {
    console.error(`[TRUST] Error guardando: ${e.message}`)
  }
}

function getLocalIP() {
  const interfaces = os.networkInterfaces()
  const candidates = []
  for (const name of Object.keys(interfaces)) {
    for (const iface of interfaces[name]) {
      if (iface.family === 'IPv4' && !iface.internal) {
        if (iface.address.startsWith('192.168.56.')) continue
        candidates.push(iface.address)
      }
    }
  }
  const preferred = candidates.find(ip => 
    ip.startsWith('192.168.0.') || 
    ip.startsWith('192.168.1.') ||
    ip.startsWith('192.168.100.')
  )
  return preferred || candidates[0] || '127.0.0.1'
}

const MIME_TYPES = {
  '.html': 'text/html',
  '.js': 'text/javascript',
  '.css': 'text/css',
  '.json': 'application/json',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.gif': 'image/gif',
  '.svg': 'image/svg+xml',
  '.wav': 'audio/wav',
  '.mp4': 'video/mp4',
  '.woff': 'application/font-woff',
  '.ttf': 'application/font-ttf',
  '.eot': 'application/vnd.ms-fontobject',
  '.otf': 'application/font-otf',
  '.wasm': 'application/wasm'
}

function serveApp() {
  const server = http.createServer(async (req, res) => {
    try {
      let requestUrl = req.url === '/' ? '/index.html' : req.url
      requestUrl = requestUrl.split('?')[0]
      
      const filePath = path.join(__dirname, '../renderer', requestUrl)
      
      if (!filePath.startsWith(path.join(__dirname, '../renderer'))) {
        res.statusCode = 403
        res.end()
        return
      }

      const ext = path.extname(filePath).toLowerCase()
      const contentType = MIME_TYPES[ext] || 'application/octet-stream'

      const content = await fs.promises.readFile(filePath)
      res.writeHead(200, { 'Content-Type': contentType })
      res.end(content)
    } catch (e) {
      if (e.code === 'ENOENT') {
        res.statusCode = 404
        res.end()
      } else {
        res.statusCode = 500
        res.end()
        console.error(`[SERVER] Error sirviendo ${req.url}: ${e.message}`)
      }
    }
  })
  return server
}

function createWindow() {
  const win = new BrowserWindow({
    width: 1024,
    height: 768,
    show: false,
    frame: false,
    autoHideMenuBar: true,
    icon,
    webPreferences: {
      preload: join(__dirname, '../preload/index.js'),
      sandbox: false,
      contextIsolation: true,
      // La musica y el progreso siguen a ritmo normal con la ventana oculta
      backgroundThrottling: false,
      webSecurity: false,
      webviewTag: true // Habilitar webview por si acaso
    }
  })

  win.webContents.setUserAgent("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36")

  // DevTools solo en desarrollo
  if (is.dev && process.env['ELECTRON_RENDERER_URL']) {
    win.webContents.openDevTools({ mode: 'detach' })
  }

  win.on('ready-to-show', () => {
    if (!iniciarOculta) {
      win.maximize()
      win.show()
    }
    win.webContents.send('SET_IP', getLocalIP())
  })

  // Cerrar = ocultar en la bandeja, para seguir sonando y controlando mientras se juega
  win.on('close', (e) => {
    if (saliendo) return
    e.preventDefault()
    win.hide()
  })

  // Detectar minimizacion
  win.on('minimize', () => win.webContents.send('APP_MINIMIZED'))
  win.on('restore', () => win.webContents.send('APP_RESTORED'))

  return win
}

// --- INSTANCIA UNICA ---
// Una segunda instancia chocaria con los puertos 47777/47778: en su lugar se
// cierra y se trae al frente la ventana de la instancia que ya esta abierta.
const esInstanciaPrincipal = app.requestSingleInstanceLock()
if (!esInstanciaPrincipal) {
  app.quit()
} else {
  app.on('second-instance', () => {
    if (mainWindow && !mainWindow.isDestroyed()) {
      if (mainWindow.isMinimized()) mainWindow.restore()
      mainWindow.show()
      mainWindow.focus()
    }
  })
}

// --- APP READY ---
app.whenReady().then(() => {
  if (!esInstanciaPrincipal) return

  electronApp.setAppUserModelId('com.electron')

  inicializarRutas()
  trustedDevices = cargarDispositivosConfianza()
  cargarPlaybackSettings() // <--- Nueva llamada para cargar configuraciones guardadas
  console.log(`Dispositivos cargados: ${trustedDevices.length}`)

  iniciarServidores()

  // Bandeja y atajos globales (FEAT-03)
  iniciarControlesSistema({
    icono: icon,
    teclasMultimedia: playbackSettings.teclasMultimedia !== false,
    acciones: {
      alternar: () => mainWindow?.webContents.send('ALTERNAR_REPRODUCCION'),
      siguiente: () => irASiguiente(),
      anterior: () => irAAnterior(),
      subirVolumen: () => mainWindow?.webContents.send('CAMBIAR_VOLUMEN_MUSICA', 10),
      bajarVolumen: () => mainWindow?.webContents.send('CAMBIAR_VOLUMEN_MUSICA', -10),
      mostrar: () => {
        if (!mainWindow || mainWindow.isDestroyed()) return
        if (mainWindow.isMinimized()) mainWindow.restore()
        mainWindow.show()
        mainWindow.focus()
      },
      salir: () => {
        saliendo = true
        app.quit()
      }
    }
  })
  aplicarInicioConWindows()

  app.on('browser-window-created', (_, window) => {
    optimizer.watchWindowShortcuts(window)
  })

  if (is.dev && process.env['ELECTRON_RENDERER_URL']) {
     mainWindow = createWindow()
     mainWindow.loadURL(process.env['ELECTRON_RENDERER_URL'])
  } else {
     try {
       const staticServer = serveApp()
       staticServer.on('error', (err) => console.error(`Server Error: ${err.message}`))
       
       staticServer.listen(0, 'localhost', () => {
          try {
            const port = staticServer.address().port
            console.log(`Server listening on port ${port}`)
            
            mainWindow = createWindow()
            
            const url = `http://localhost:${port}`
            mainWindow.loadURL(url).catch(e => console.error(`LoadURL Error: ${e.message}`))
            
          } catch (innerE) {
            console.error(`Error inside listen callback: ${innerE.message}`)
          }
       })
     } catch (e) {
        console.error(`Error setting up server: ${e.message}`)
     }
  }

  // Headers YouTube - DESACTIVAR EN PROD SI USAMOS LOCALHOST (Igualar a DEV)
  /*
  if (!is.dev) {
    session.defaultSession.webRequest.onBeforeSendHeaders(
      { urls: ['*://*.youtube.com/*', '*://*.google.com/*', '*://*.googlevideo.com/*'] },
      (details, callback) => {
        // ...
        callback({ cancel: false, requestHeaders: details.requestHeaders })
      }
    )
  }
  */

  app.on('activate', function () {
    if (BrowserWindow.getAllWindows().length === 0) createWindow()
  })
})

app.on('will-quit', () => cerrarControlesSistema())

// Solo en la app instalada: en desarrollo registraria el electron.exe de node_modules
function aplicarInicioConWindows() {
  if (!app.isPackaged) return
  app.setLoginItemSettings({
    openAtLogin: !!playbackSettings.iniciarConWindows,
    args: ['--oculta']
  })
}

app.on('window-all-closed', () => {
  if (process.platform !== 'darwin') {
    app.quit()
  }
})

// --- SERVIDORES UDP / WS ---
// Se crean en iniciarServidores(), solo en la instancia principal de la app,
// para que una segunda instancia no intente abrir los mismos puertos.

const DISCOVERY_PORT = 47777
const WS_PORT = 47778

let udpServer = null
let wss = null

function mostrarErrorDePuerto(funcion, protocolo, puerto, consecuencia, err) {
  const detalle =
    err.code === 'EADDRINUSE'
      ? `El puerto ${protocolo} ${puerto} ya lo esta usando otro programa.`
      : err.message
  dialog.showErrorBox(
    'PlayAudio',
    `No se pudo iniciar ${funcion} (puerto ${protocolo} ${puerto}).\n\n${detalle}\n\n${consecuencia}`
  )
}

function iniciarServidores() {
  // UDP Discovery
  udpServer = dgram.createSocket('udp4')

  udpServer.on('error', (err) => {
    console.error(`Error UDP: ${err.message}`)
    mostrarErrorDePuerto(
      'el descubrimiento automatico',
      'UDP',
      DISCOVERY_PORT,
      'El telefono no encontrara la PC solo, pero puedes conectar escribiendo la IP.',
      err
    )
    try {
      udpServer.close()
    } catch {
      /* ya estaba cerrado */
    }
  })

  udpServer.on('message', (msg, rinfo) => {
    const message = msg.toString()
    if (message.trim() === 'DISCOVER_PLAYAUDIO_REQUEST') {
      const response = JSON.stringify({
        type: 'DISCOVER_RESPONSE',
        hostname: os.hostname(),
        ip: getLocalIP(),
        port: WS_PORT
      })
      udpServer.send(response, rinfo.port, rinfo.address, (err) => {
        if (err) console.error(`Error UDP response: ${err.message}`)
      })
    }
  })

  udpServer.bind(DISCOVERY_PORT, () => {
    console.log(`UDP escuchando en ${DISCOVERY_PORT}`)
  })

  // WebSocket Server
  wss = new WebSocketServer({ port: WS_PORT })
  wss.on('error', (err) => {
    console.error(`Error WebSocket: ${err.message}`)
    mostrarErrorDePuerto(
      'la conexion con el telefono',
      'TCP',
      WS_PORT,
      'El telefono no podra conectarse hasta que se libere el puerto y reinicies PlayAudio.',
      err
    )
  })
  wss.on('connection', manejarConexion)

  setInterval(sondearVolumen, 1000)
}

// Solo los sockets emparejados reciben el estado de la PC
function clientesEmparejados() {
  if (!wss) return []
  return [...wss.clients].filter((client) => client.isPaired && client.readyState === 1)
}

function broadcast(data) {
  const payload = JSON.stringify(data)
  clientesEmparejados().forEach((client) => client.send(payload))
}

function sendAppStatus() {
  if (mainWindow && !mainWindow.isDestroyed()) {
    const status = {
      connectedClients: clientesEmparejados().length,
      queueSize: currentQueue.length,
      queue: currentQueue,
      suggestedTracks: suggestedTracks,
      currentTrackIndex: currentTrackIndex,
      autoplaySugeridas: autoplaySugeridaActivo,
      playbackSettings: playbackSettings
    }
    mainWindow.webContents.send('APP_STATUS', status)
  }
}

// Version del protocolo PC <-> telefono (MEJ-23). Subirla si cambian los mensajes.
const PROTOCOL_VERSION = 2
let revisionEstado = 0

// Estado completo para el telefono en un solo mensaje (MEJ-18): cola, indice,
// sugeridas y ajustes. La posicion va aparte en MUSIC_PROGRESS. `rev` crece con
// cada envio para que el telefono descarte mensajes viejos.
function enviarColaYSugeridas(wsCliente) {
  revisionEstado++
  const mensaje = {
    type: 'STATE_SNAPSHOT',
    protocolVersion: PROTOCOL_VERSION,
    rev: revisionEstado,
    queue: currentQueue,
    currentIndex: currentTrackIndex,
    suggestedTracks: suggestedTracks,
    autoplaySugeridas: autoplaySugeridaActivo,
    playbackSettings
  }
  if (wsCliente) {
    if (wsCliente.readyState === 1) wsCliente.send(JSON.stringify(mensaje))
  } else {
    broadcast(mensaje)
  }
}

// --- EMPAREJAMIENTO ---
// Codigo de un solo uso que la PC muestra en un QR (FEAT-04). El telefono que
// lo envia queda de confianza sin aviso y el codigo se renueva.
const LETRAS_CODIGO = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'
function generarCodigo() {
  return [...crypto.randomBytes(6)].map((b) => LETRAS_CODIGO[b % LETRAS_CODIGO.length]).join('')
}
let codigoEmparejamiento = generarCodigo()

function datosEmparejamiento() {
  return { ip: getLocalIP(), puerto: WS_PORT, codigo: codigoEmparejamiento }
}

function renovarCodigo() {
  codigoEmparejamiento = generarCodigo()
  if (mainWindow && !mainWindow.isDestroyed()) {
    mainWindow.webContents.send('DATOS_EMPAREJAMIENTO', datosEmparejamiento())
  }
}

// Marca un telefono como de confianza y devuelve su token: el telefono lo guarda
// y lo presenta al reconectar, asi conocer su id no basta para suplantarlo.
function confiarEnDispositivo(idTelefono, nombre) {
  let entrada = trustedDevices.find((d) => d.id === idTelefono)
  if (!entrada) {
    entrada = { id: idTelefono, name: nombre, date: new Date().toISOString() }
    trustedDevices.push(entrada)
  }
  if (!entrada.token) entrada.token = crypto.randomBytes(16).toString('hex')
  entrada.name = nombre
  guardarDispositivosConfianza(trustedDevices)
  return entrada.token
}

let pendingPairRequests = new Map()

function quitarSolicitudesPendientes(ws) {
  for (const [id, pendiente] of pendingPairRequests) {
    if (pendiente.ws === ws) pendingPairRequests.delete(id)
  }
}

// Marca el socket como emparejado y le envia todo el estado actual: los pedidos
// que el telefono hace mientras espera la aprobacion se ignoran.
async function aceptarEmparejamiento(ws, token) {
  ws.isPaired = true
  quitarSolicitudesPendientes(ws)

  ws.send(
    JSON.stringify({
      type: 'PAIR_ACCEPTED',
      protocolVersion: PROTOCOL_VERSION,
      ...(token ? { token } : {})
    })
  )
  enviarColaYSugeridas(ws)

  if (mainWindow && !mainWindow.isDestroyed()) {
    mainWindow.webContents.send('CLIENT_CONNECTED')
    mainWindow.webContents.send('SET_IP', getLocalIP())
    // El renderer responde con un MUSIC_PROGRESS inmediato
    mainWindow.webContents.send('REQUEST_PROGRESS')
  }
  sendAppStatus()

  try {
    const vol = await loudness.getVolume()
    const muted = await loudness.getMuted()
    if (ws.readyState === 1) ws.send(JSON.stringify({ type: 'STATE_CHANGED', volume: vol, muted }))
  } catch (err) {
    console.error(`Error obteniendo volumen: ${err.message}`)
  }
}

function manejarSolicitudEmparejamiento(ws, data) {
  // El telefono puede enviar mas de un PAIR_REQUEST por conexion
  if (ws.isPaired) return

  const deviceName = String(data.deviceName || 'Dispositivo Desconocido')
  if ((data.protocolVersion || 1) < PROTOCOL_VERSION) {
    console.warn(`[WS] ${deviceName} usa el protocolo ${data.protocolVersion || 1}; conviene actualizar la app del telefono`)
  }
  // Identidad persistente que manda el telefono (BUG-10). Las entradas antiguas
  // solo tienen nombre y valen unicamente para apps viejas que no envian id:
  // en Android el nombre solia ser "localhost" para todos los telefonos.
  const idTelefono = typeof data.deviceId === 'string' ? data.deviceId : ''
  const token = typeof data.token === 'string' ? data.token : ''
  const codigo = typeof data.codigo === 'string' ? data.codigo.trim().toUpperCase() : ''

  // Escaneo del QR: codigo correcto -> de confianza al instante (FEAT-04)
  if (idTelefono && codigo && codigo === codigoEmparejamiento) {
    const nuevoToken = confiarEnDispositivo(idTelefono, deviceName)
    renovarCodigo()
    aceptarEmparejamiento(ws, nuevoToken)
    return
  }

  // De confianza: por id, y si ya tiene token, el token tiene que coincidir
  const entrada = idTelefono
    ? trustedDevices.find((d) => d.id === idTelefono)
    : trustedDevices.find((d) => !d.id && d.name === deviceName)
  if (entrada && (!entrada.token || entrada.token === token)) {
    aceptarEmparejamiento(ws, idTelefono ? confiarEnDispositivo(idTelefono, deviceName) : undefined)
    return
  }

  // Ya hay una solicitud de este socket esperando respuesta: no abrir otro modal
  for (const pendiente of pendingPairRequests.values()) {
    if (pendiente.ws === ws) return
  }

  const deviceId = Math.random().toString(36).substring(7) // id de la solicitud
  pendingPairRequests.set(deviceId, { ws, deviceName, idTelefono })
  if (mainWindow) {
    mainWindow.webContents.send('PAIR_REQUEST_UI', { deviceName, deviceId })
    if (mainWindow.isMinimized()) mainWindow.restore()
    mainWindow.focus()
  }
}

// WebSocket Logic
function manejarConexion(ws) {
  ws.isPaired = false

  // Sin este listener, un frame invalido de cualquier equipo de la red
  // lanzaria una excepcion no capturada en el proceso main.
  ws.on('error', (err) => console.error(`[WS] Error en cliente: ${err.message}`))

  ws.on('close', () => {
    quitarSolicitudesPendientes(ws)
    sendAppStatus()
  })

  ws.on('message', async (message) => {
    try {
      const msgString = message.toString()
      const data = JSON.parse(msgString)
      if (!data || typeof data.type !== 'string') return

      if (data.type === 'PAIR_REQUEST') {
        manejarSolicitudEmparejamiento(ws, data)
        return
      }

      // A partir de aqui, solo dispositivos emparejados
      if (!ws.isPaired) {
        console.warn(`[WS] ${data.type} ignorado: el dispositivo no esta emparejado`)
        return
      }

      if (data.type === 'SET_VOLUME') {
        await loudness.setVolume(data.value)
        broadcast({ type: 'STATE_CHANGED', volume: data.value, muted: false }) // Simplificado
      } else if (data.type === 'TOGGLE_MUTE') {
        const currentMute = await loudness.getMuted()
        await loudness.setMuted(!currentMute)
        broadcast({ type: 'STATE_CHANGED', volume: await loudness.getVolume(), muted: !currentMute })
      } else if (data.type === 'MUSIC_PLAY') {
         if (mainWindow) mainWindow.webContents.send('MUSIC_PLAY', data.url)
         currentTrackUrl = data.url
      } else if (data.type === 'MUSIC_PAUSE') {
         if (mainWindow) mainWindow.webContents.send('MUSIC_PAUSE')
      } else if (data.type === 'SET_MUSIC_VOLUME') {
         if (mainWindow) mainWindow.webContents.send('SET_MUSIC_VOLUME', data.value)
      } else if (data.type === 'MUSIC_SEEK') {
         if (mainWindow) mainWindow.webContents.send('MUSIC_SEEK', data.value)
      } else if (data.type === 'SYNC_QUEUE') {
         currentQueue = data.queue || []
         sendAppStatus()
        } else if (data.type === 'SYNC_SETTINGS') {
          playbackSettings = {
            ...playbackSettings,
            repeatMode: normalizarRepeticion(data.repeatMode),
            autoplay: data.autoplay || false
          }
          autoplaySugeridaActivo = playbackSettings.autoplay
          guardarPlaybackSettings()
        } else if (data.type === 'SYNC_PLAYBACK_SETTINGS') {
          playbackSettings = {
            ...playbackSettings,
            repeatMode: normalizarRepeticion(data.repeatMode || playbackSettings.repeatMode),
            audioQuality: data.audioQuality ?? playbackSettings.audioQuality,
            skipSilence: data.skipSilence ?? playbackSettings.skipSilence,
            mixMode: data.mixMode ?? playbackSettings.mixMode,
            mixTransitionDuration: data.mixTransitionDuration ?? playbackSettings.mixTransitionDuration,
            equalizerBands: data.equalizerBands || playbackSettings.equalizerBands
          }
          guardarPlaybackSettings()
          // Enviar al renderer
          if (mainWindow) mainWindow.webContents.send('PLAYBACK_SETTINGS', playbackSettings)
          enviarColaYSugeridas(null)
          sendAppStatus()
       } else if (data.type === 'GET_QUEUE') {
         ws.send(JSON.stringify({ type: 'RESTORE_QUEUE', queue: currentQueue }))
      } else if (data.type === 'GET_QUEUE_AND_SUGGESTIONS') {
        // El movil pide la cola y sugeridas actuales de la PC
        enviarColaYSugeridas(ws)
      } else if (data.type === 'ADD_TO_QUEUE') {
        // Movil agrega canciones a la cola de la PC
        const tracksNuevos = data.tracks || (data.track ? [data.track] : [])
        let agrego = false
        for (const t of tracksNuevos) {
          if (t && t.url && !currentQueue.some(q => q.videoId === t.videoId)) {
            currentQueue.push(t)
            agrego = true
          }
        }
        if (agrego) {
          sendAppStatus()
          enviarColaYSugeridas(null)
          // Generar sugeridas si es la primera cancion y no hay
          if (suggestedTracks.length < 3) {
            const semilla = currentQueue[currentTrackIndex] || currentQueue[0]
            if (semilla) buscarSugeridasPC(semilla)
          }
        }
      } else if (data.type === 'PLAY_TRACK_FROM_REMOTE') {
        // Movil solicita reproducir un track especifico
        const track = data.track
        if (!track || !track.url) return
        const idxExistente = currentQueue.findIndex(q => q.videoId === track.videoId)
        if (idxExistente === -1) {
          currentQueue.push(track)
          currentTrackIndex = currentQueue.length - 1
        } else {
          currentTrackIndex = idxExistente
        }
        currentTrackUrl = track.url
        reproducirEnPC(track.url)
        sendAppStatus()
        enviarColaYSugeridas(null)
        // Buscar sugeridas basadas en este track
        buscarSugeridasPC(track)
      } else if (data.type === 'PLAY_PLAYLIST_FROM_REMOTE') {
        // Movil envia una playlist completa para reproducir
        const tracks = data.tracks || []
        if (tracks.length === 0) return
        currentQueue = [...tracks]
        currentTrackIndex = 0
        currentTrackUrl = tracks[0].url
        // Usa reproducirEnPC para que el mixMode tambien aplique al saltar de playlist (si esta activo)
        reproducirEnPC(tracks[0].url)
        sendAppStatus()
        enviarColaYSugeridas(null)
        // Generar sugeridas basadas en la primera cancion
        buscarSugeridasPC(tracks[0])
      } else if (data.type === 'REORDER_QUEUE') {
        // Movil reordena la cola
        let { oldIndex, newIndex } = data
        if (oldIndex < 0 || oldIndex >= currentQueue.length) return
        if (newIndex < 0) newIndex = 0
        if (newIndex >= currentQueue.length) newIndex = currentQueue.length - 1
        const [item] = currentQueue.splice(oldIndex, 1)
        currentQueue.splice(newIndex, 0, item)
        // Actualizar currentTrackIndex
        if (currentTrackIndex === oldIndex) currentTrackIndex = newIndex
        else if (oldIndex < currentTrackIndex && newIndex >= currentTrackIndex) currentTrackIndex--
        else if (oldIndex > currentTrackIndex && newIndex <= currentTrackIndex) currentTrackIndex++
        sendAppStatus()
        enviarColaYSugeridas(null)
      } else if (data.type === 'REMOVE_FROM_QUEUE') {
        // Movil elimina un track de la cola
        const idx = data.index
        if (idx >= 0 && idx < currentQueue.length) {
          currentQueue.splice(idx, 1)
          if (idx < currentTrackIndex) currentTrackIndex--
          else if (idx === currentTrackIndex && currentQueue.length > 0) {
            const next = currentQueue[currentTrackIndex] || currentQueue[currentTrackIndex - 1]
            if (next) {
              currentTrackUrl = next.url
              if (mainWindow) mainWindow.webContents.send('MUSIC_PLAY', next.url)
            }
          }
          sendAppStatus()
          enviarColaYSugeridas(null)
        }
      } else if (data.type === 'PC_LIMPIAR_COLA') {
        // Movil limpia toda la cola
        currentQueue = []
        currentTrackIndex = -1
        currentTrackUrl = ''
        if (mainWindow) {
          mainWindow.webContents.send('MUSIC_PAUSE')
          mainWindow.webContents.send('MUSIC_STOP')
        }
        enviarColaYSugeridas(null)
        sendAppStatus()
      } else if (data.type === 'TOGGLE_AUTOPLAY_SUGERIDAS') {
        autoplaySugeridaActivo = !autoplaySugeridaActivo
        guardarPlaybackSettings()
        sendAppStatus()
        enviarColaYSugeridas(null)
      } else if (data.type === 'RELOAD_SUGGESTIONS') {
        // Movil pide refrescar sugeridas
        const semilla = currentQueue[currentTrackIndex] || currentQueue[currentQueue.length - 1]
        if (semilla) buscarSugeridasPC(semilla, true)
      } else if (data.type === 'SYNC_SUGGESTIONS') {
        // Compatibilidad: si viene del movil modo antiguo, ignorar cuando la PC ya tiene sugeridas
        if (suggestedTracks.length === 0) suggestedTracks = data.suggestions || []
      } else if (data.type === 'GET_CURRENT_STATE') {
         // El movil solicita el estado actual: pedirle al renderer que envie un MUSIC_PROGRESS inmediato
         if (mainWindow) mainWindow.webContents.send('REQUEST_PROGRESS')
      } else if (data.type === 'TRANSFER_SESSION') {
        // El telefono pasa su musica a la PC (FEAT-01): cola desde la cancion
        // actual y el segundo en que iba
        const tracks = Array.isArray(data.tracks) ? data.tracks.filter((t) => t && t.url) : []
        if (tracks.length === 0) return
        currentQueue = tracks
        currentTrackIndex = 0
        currentTrackUrl = tracks[0].url
        const inicio = Math.max(0, Math.floor(Number(data.position) || 0))
        if (mainWindow) {
          mainWindow.webContents.send('MUSIC_PLAY', inicio > 0 ? `${tracks[0].url}#t=${inicio}` : tracks[0].url)
        }
        sendAppStatus()
        enviarColaYSugeridas(null)
        if (suggestedTracks.length < 5) buscarSugeridasPC(tracks[0])
      } else if (data.type === 'MUSIC_NEXT') {
        irASiguiente()
      } else if (data.type === 'MUSIC_PREVIOUS') {
        irAAnterior()
      } else if (data.type === 'MUSIC_RESUME') {
        // Reanudar sin recargar el video (antes se usaba MUSIC_PLAY con #t=)
        if (mainWindow) mainWindow.webContents.send('MUSIC_RESUME')
      } else if (data.type === 'DISCONNECT_CLIENT') {
         ws.close()
      }
    } catch (e) {
      console.error(`WS Message Error: ${e.message}`)
    }
  })
}

// Polling Volumen: solo con telefonos emparejados, que son los unicos que lo usan
let lastVolume = 0
let lastMuted = false
async function sondearVolumen() {
  if (clientesEmparejados().length === 0) return
  try {
    const vol = await loudness.getVolume()
    const muted = await loudness.getMuted()
    if (vol !== lastVolume || muted !== lastMuted) {
      lastVolume = vol
      lastMuted = muted
      broadcast({ type: 'STATE_CHANGED', volume: vol, muted: muted })
    }
  } catch {
    /* loudness puede fallar puntualmente; se reintenta en el siguiente ciclo */
  }
}

// --- IPC HANDLERS ---

ipcMain.on('DISCONNECT_DEVICE', () => {
  if (mainWindow) {
    mainWindow.webContents.send('MUSIC_PAUSE')
    mainWindow.webContents.send('MUSIC_STOP')
  }
  currentQueue = [] 
  wss?.clients.forEach((client) => {
    if (client.readyState === 1) {
      client.send(JSON.stringify({ type: 'FORCE_DISCONNECT' }))
      client.close()
    }
  })
  sendAppStatus()
  if (mainWindow) mainWindow.webContents.send('CLIENT_DISCONNECTED')
})

ipcMain.on('PAIR_RESPONSE', (event, { deviceId, accepted, trusted }) => {
  const pending = pendingPairRequests.get(deviceId)
  if (pending && pending.ws && pending.ws.readyState === 1) {
    if (accepted) {
      let token
      if (trusted) {
        if (pending.idTelefono) {
          token = confiarEnDispositivo(pending.idTelefono, pending.deviceName)
        } else if (!trustedDevices.some((d) => d.name === pending.deviceName)) {
          // App de telefono vieja, sin id: confianza por nombre como antes
          trustedDevices.push({ name: pending.deviceName, date: new Date().toISOString() })
          guardarDispositivosConfianza(trustedDevices)
        }
      }
      aceptarEmparejamiento(pending.ws, token)
    } else {
      pending.ws.send(JSON.stringify({ type: 'PAIR_REJECTED' }))
      pending.ws.close()
    }
  }
  pendingPairRequests.delete(deviceId)
})

let tituloEnBandeja = ''
ipcMain.on('MUSIC_PROGRESS', (event, data) => {
  if (data.title && data.title !== tituloEnBandeja) {
    tituloEnBandeja = data.title
    actualizarCancionEnBandeja(data.title)
  }
  // Con videoId, autor e indice: el telefono ya no los deduce del thumbnail (MEJ-19)
  const actual = currentQueue[currentTrackIndex]
  broadcast({
    type: 'MUSIC_PROGRESS',
    ...data,
    videoId: data.videoId || actual?.videoId || '',
    author: data.author || actual?.author || '',
    currentIndex: currentTrackIndex
  })
})

ipcMain.on('MUSIC_ENDED', () => {
  if (mainWindow && !mainWindow.isDestroyed()) {
    broadcast({ type: 'MUSIC_ENDED' })
    avanzarEnCola()
  } else {
    avanzarEnCola()
  }
})

// Reproduce un URL en la PC usando crossfade si el Mix Mode esta activo
function reproducirEnPC(url, forzarDirecto = false) {
  if (!mainWindow || mainWindow.isDestroyed()) return
  if (!forzarDirecto && playbackSettings.mixMode) {
    mainWindow.webContents.send('MUSIC_PLAY_WITH_CROSSFADE', url)
  } else {
    mainWindow.webContents.send('MUSIC_PLAY', url)
  }
  broadcast({ type: 'NOW_PLAYING', url })
}

// Avanza en la cola. Si se acaban las canciones, usa sugeridas (si autoplay activo)
function avanzarEnCola(forzarSiguiente = false) {
  if (playbackSettings.repeatMode === 'single' && !forzarSiguiente) {
    // Repetir la cancion actual
    if (currentTrackUrl) reproducirEnPC(currentTrackUrl, true)
    return
  }

  let nextIndex = currentTrackIndex + 1
  if (nextIndex >= currentQueue.length) {
    if (playbackSettings.repeatMode === 'all' && currentQueue.length > 0) {
      nextIndex = 0
    } else if (autoplaySugeridaActivo && suggestedTracks.length > 0) {
      // Tomar la primera sugerida y moverla a la cola
      const sugerida = suggestedTracks.shift()
      currentQueue.push(sugerida)
      nextIndex = currentQueue.length - 1
      // Si quedan pocas sugeridas, generar mas
      if (suggestedTracks.length < 3) {
        const semilla = currentQueue[currentTrackIndex] || sugerida
        buscarSugeridasPC(semilla)
      }
    } else {
      nextIndex = -1
    }
  }

  if (nextIndex >= 0 && nextIndex < currentQueue.length) {
    currentTrackIndex = nextIndex
    const nextTrack = currentQueue[nextIndex]
    currentTrackUrl = nextTrack.url
    // Usar crossfade si mixMode activo
    reproducirEnPC(nextTrack.url)
    sendAppStatus()
    enviarColaYSugeridas(null)
  }
}

// Video no reproducible: remover de cola y avanzar
ipcMain.on('MUSIC_ERROR', (event, videoId) => {
  // Quitar el video fallido de la cola y seguir con el que venía después
  // (antes se buscaba el índice del video ya borrado y se volvía al primero).
  const idxFallido = currentQueue.findIndex(
    (t) => t.videoId === videoId || (t.url || '').includes(videoId)
  )
  if (idxFallido >= 0) {
    currentQueue.splice(idxFallido, 1)
    // Si era la actual, retroceder uno: avanzarEnCola toma la que ocupó su lugar
    if (idxFallido <= currentTrackIndex) currentTrackIndex--
  }

  // Notificar al movil para que remueva el video
  broadcast({ type: 'MUSIC_ERROR', videoId: videoId })

  // Aunque se repita una canción, no reintentar la que falló
  avanzarEnCola(true)
  sendAppStatus()
  enviarColaYSugeridas(null)
})

// Los tokens no salen del proceso main
function sinTokens(lista) {
  return lista.map((d) => {
    const copia = { ...d }
    delete copia.token
    return copia
  })
}

ipcMain.handle('GET_TRUSTED_DEVICES', () => sinTokens(trustedDevices))
ipcMain.handle('GET_DATOS_EMPAREJAMIENTO', () => datosEmparejamiento())
ipcMain.handle('REMOVE_TRUSTED_DEVICE', (event, deviceName) => {
  trustedDevices = trustedDevices.filter((d) => d.name !== deviceName)
  guardarDispositivosConfianza(trustedDevices)
  return sinTokens(trustedDevices)
})

ipcMain.on('MINIMIZE_APP', () => {
  if (mainWindow) mainWindow.minimize()
})

// El boton X de la barra propia oculta en la bandeja (FEAT-03)
ipcMain.on('CLOSE_APP', () => {
  if (mainWindow) mainWindow.hide()
})

// --- BUSQUEDA YOUTUBE via Invidious (sin CORS, proceso main) ---
const INVIDIOUS_HOSTS = [
  'inv.nadeko.net',
  'invidious.nerdvpn.de',
  'yewtu.be',
  'invidious.privacyredirect.com',
  'iv.melmac.space',
  'invidious.slipfox.xyz',
]

async function buscarEnInvidious(query, hostIdx = 0) {
  if (hostIdx >= INVIDIOUS_HOSTS.length) return null
  const host = INVIDIOUS_HOSTS[hostIdx]
  const fields = 'videoId,title,author,lengthSeconds,videoThumbnails'
  const ruta = `/api/v1/search?q=${encodeURIComponent(query)}&type=video&fields=${fields}`

  return new Promise((resolve) => {
    const timeout = setTimeout(() => {
      resolve(null)
    }, 8000)

    try {
      /* net.request de Electron: no tiene restricciones CORS ni TLS */
      const req = net.request({
        method: 'GET',
        protocol: 'https:',
        hostname: host,
        path: ruta,
        headers: {
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
          Accept: 'application/json',
        }
      })

      let data = ''
      req.on('response', (res) => {
        if (res.statusCode !== 200) {
          clearTimeout(timeout)
          resolve(null)
          return
        }
        res.on('data', (chunk) => { data += chunk.toString() })
        res.on('end', () => {
          clearTimeout(timeout)
          try {
            const json = JSON.parse(data)
            if (Array.isArray(json)) resolve(json)
            else resolve(null)
          } catch {
            resolve(null)
          }
        })
        res.on('error', () => { clearTimeout(timeout); resolve(null) })
      })
      req.on('error', () => { clearTimeout(timeout); resolve(null) })
      req.end()
    } catch {
      clearTimeout(timeout)
      resolve(null)
    }
  })
}

// --- SUGERIDAS EN LA PC ---

// Palabras clave para filtrar musica
const MUSICA_KEYWORDS = ['music', 'song', 'official', 'audio', 'lyrics', 'live', 'concert', 'album', 'remix', 'cover', 'ft', 'feat']

function esMusica(titulo) {
  const t = (titulo || '').toLowerCase()
  return MUSICA_KEYWORDS.some(k => t.includes(k))
}

function esDuplicadoPC(videoId) {
  return currentQueue.some(t => t.videoId === videoId) ||
         suggestedTracks.some(t => t.videoId === videoId) ||
         (currentTrackUrl || '').includes(videoId)
}

async function buscarSugeridasPC(track, forceRefresh = false) {
  if (esBuscandoSugeridas) return
  esBuscandoSugeridas = true

  try {
    const nuevasSugeridas = []
    // Buscar por artista
    const queryArtista = `${track.author} music`
    const resultados = await buscarEnInvidious(queryArtista)
    if (resultados) {
      for (const v of resultados) {
        if (!esDuplicadoPC(v.videoId) && esMusica(v.title) && nuevasSugeridas.length < 20) {
          const thumb = (v.videoThumbnails || [])[0]?.url || `https://img.youtube.com/vi/${v.videoId}/mqdefault.jpg`
          nuevasSugeridas.push({
            videoId: v.videoId,
            title: v.title,
            author: v.author,
            thumbnailUrl: thumb,
            url: `https://www.youtube.com/watch?v=${v.videoId}`,
            duration: v.lengthSeconds || 0,
          })
        }
      }
    }

    // Si no hay suficientes, buscar por titulo
    if (nuevasSugeridas.length < 5) {
      const queryTitulo = forceRefresh ? `Mix ${track.author}` : `${track.title} ${track.author}`
      const resultados2 = await buscarEnInvidious(queryTitulo)
      if (resultados2) {
        for (const v of resultados2) {
          if (!esDuplicadoPC(v.videoId) && esMusica(v.title) && nuevasSugeridas.length < 20) {
            const thumb = (v.videoThumbnails || [])[0]?.url || `https://img.youtube.com/vi/${v.videoId}/mqdefault.jpg`
            nuevasSugeridas.push({
              videoId: v.videoId,
              title: v.title,
              author: v.author,
              thumbnailUrl: thumb,
              url: `https://www.youtube.com/watch?v=${v.videoId}`,
              duration: v.lengthSeconds || 0,
            })
          }
        }
      }
    }

    if (forceRefresh) nuevasSugeridas.sort(() => Math.random() - 0.5)
    suggestedTracks = [...suggestedTracks, ...nuevasSugeridas].slice(0, 30)
    sendAppStatus()
    enviarColaYSugeridas(null)
  } catch (e) {
    console.error(`[SUGERIDAS] Error: ${e.message}`)
  } finally {
    esBuscandoSugeridas = false
  }
}

ipcMain.handle('BUSCAR_YOUTUBE', async (event, query) => {
  if (!query || !query.trim()) return { ok: false, resultados: [] }
  for (let i = 0; i < INVIDIOUS_HOSTS.length; i++) {
    const resultado = await buscarEnInvidious(query, i)
    if (resultado && resultado.length > 0) {
      return { ok: true, resultados: resultado.slice(0, 20) }
    }
  }
  return { ok: false, resultados: [] }
})


// --- CONTROL DESDE LA PC ---

/* Reproducir un track directamente desde la busqueda de la PC */
ipcMain.on('PC_REPRODUCIR', (event, track) => {
  if (!track || !track.url) return
  const yaEnCola = currentQueue.some(t => t.videoId === track.videoId)
  if (!yaEnCola) {
    currentQueue.push(track)
    currentTrackIndex = currentQueue.length - 1
  } else {
    currentTrackIndex = currentQueue.findIndex(t => t.videoId === track.videoId)
  }
  currentTrackUrl = track.url
  reproducirEnPC(track.url)
  enviarColaYSugeridas(null)
  sendAppStatus()
  // Buscar sugeridas basadas en este track
  if (suggestedTracks.length < 5) buscarSugeridasPC(track)
})

/* Agregar a la cola desde la PC */
ipcMain.on('PC_AGREGAR_COLA', (event, track) => {
  if (!track || !track.url) return
  const yaEnCola = currentQueue.some(t => t.videoId === track.videoId)
  if (!yaEnCola) {
    currentQueue.push(track)
    enviarColaYSugeridas(null)
    sendAppStatus()
    if (suggestedTracks.length < 3) buscarSugeridasPC(track)
  }
})

/* Eliminar de la cola por indice */
ipcMain.on('PC_ELIMINAR_COLA', (event, idx) => {
  if (idx >= 0 && idx < currentQueue.length) {
    currentQueue.splice(idx, 1)
    if (idx < currentTrackIndex) currentTrackIndex--
    enviarColaYSugeridas(null)
    sendAppStatus()
  }
})

/* Limpiar toda la cola */
ipcMain.on('PC_LIMPIAR_COLA', (event) => {
  currentQueue = []
  currentTrackIndex = -1
  currentTrackUrl = ''
  
  if (mainWindow) {
    mainWindow.webContents.send('MUSIC_PAUSE')
    mainWindow.webContents.send('MUSIC_STOP')
  }

  enviarColaYSugeridas(null)
  sendAppStatus()
})


/* Ir a la siguiente cancion (PC) */
ipcMain.on('PC_SIGUIENTE', () => irASiguiente())

/* Ir a la cancion anterior (PC) */
ipcMain.on('PC_ANTERIOR', () => irAAnterior())

// Siguiente / anterior, desde la PC o desde el teléfono (MUSIC_NEXT / MUSIC_PREVIOUS)
function irASiguiente() {
  avanzarEnCola(true)
}

function irAAnterior() {
  const prevIndex = currentTrackIndex - 1
  if (prevIndex < 0 || prevIndex >= currentQueue.length) return
  currentTrackIndex = prevIndex
  const prev = currentQueue[prevIndex]
  currentTrackUrl = prev.url
  reproducirEnPC(prev.url)
  sendAppStatus()
  enviarColaYSugeridas(null)
}

/* Toggle autoplay de sugeridas desde la PC */
ipcMain.on('PC_TOGGLE_AUTOPLAY', () => {
  autoplaySugeridaActivo = !autoplaySugeridaActivo
  guardarPlaybackSettings()
  sendAppStatus()
  enviarColaYSugeridas(null)
})

/* Recargar sugeridas desde la PC */
ipcMain.on('PC_RECARGAR_SUGERIDAS', () => {
  if (currentQueue.length > 0) {
    buscarSugeridasPC(currentQueue[currentTrackIndex] || currentQueue[0])
  }
})

// Nuevos ajustes guardados desde la interfaz de usuario de PC
ipcMain.on('SET_PLAYBACK_SETTINGS_FROM_PC', (event, newSettings) => {
  playbackSettings = { ...playbackSettings, ...newSettings }
  if ('teclasMultimedia' in newSettings) registrarAtajos(playbackSettings.teclasMultimedia)
  if ('iniciarConWindows' in newSettings) aplicarInicioConWindows()
  autoplaySugeridaActivo = playbackSettings.autoplay !== undefined ? playbackSettings.autoplay : autoplaySugeridaActivo
  guardarPlaybackSettings()
  sendAppStatus()
  // Sincronizar hacia el movil conectado
  enviarColaYSugeridas(null)
})

/* Cambiar modo de repeticion */
ipcMain.on('PC_REPETICION', (event, modo) => {
  playbackSettings.repeatMode = normalizarRepeticion(modo)
  guardarPlaybackSettings()
  // El estado completo (STATE_SNAPSHOT) lleva los ajustes al telefono
  enviarColaYSugeridas(null)
  sendAppStatus()
})
