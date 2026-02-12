import { app, BrowserWindow, ipcMain } from 'electron'
import { join } from 'path'
import { electronApp, optimizer, is } from '@electron-toolkit/utils'
import icon from '../../resources/icon.png?asset'
import { WebSocketServer } from 'ws'
import loudness from 'loudness'
import os from 'os'
import dgram from 'dgram'
import fs from 'fs'

// Forzar autoplay sin interacción del usuario
app.commandLine.appendSwitch('autoplay-policy', 'no-user-gesture-required')

function getLocalIP() {
  const interfaces = os.networkInterfaces()
  const candidates = []

  for (const name of Object.keys(interfaces)) {
    for (const iface of interfaces[name]) {
      // Ignorar internos y no IPv4
      if (iface.family === 'IPv4' && !iface.internal) {
        // Ignorar direcciones comunes de adaptadores virtuales/puentes
        // 192.168.56.x suele ser VirtualBox Host-Only
        if (iface.address.startsWith('192.168.56.')) continue
        
        candidates.push(iface.address)
      }
    }
  }

  // Priorizar IPs típicas de hogar (192.168.0.x, 192.168.1.x, 192.168.100.x)
  const preferred = candidates.find(ip => 
    ip.startsWith('192.168.0.') || 
    ip.startsWith('192.168.1.') ||
    ip.startsWith('192.168.100.')
  )

  return preferred || candidates[0] || '127.0.0.1'
}

function createWindow() {
  const mainWindow = new BrowserWindow({
    width: 1024,
    height: 768,
    show: false,
    frame: false,
    transparent: false, // Desactivado para mejor rendimiento en pantalla completa
    alwaysOnTop: false,
    autoHideMenuBar: true,
    icon,
    webPreferences: {
      preload: join(__dirname, '../preload/index.js'),
      sandbox: false,
      contextIsolation: true
    }
  })

  mainWindow.on('ready-to-show', () => {
    mainWindow.maximize()
    mainWindow.show()
    mainWindow.webContents.send('SET_IP', getLocalIP())
  })

  // Detectar minimizacion para modo juego
  mainWindow.on('minimize', () => {
    mainWindow.webContents.send('APP_MINIMIZED')
  })

  mainWindow.on('restore', () => {
    mainWindow.webContents.send('APP_RESTORED')
  })

  if (is.dev && process.env['ELECTRON_RENDERER_URL']) {
    mainWindow.loadURL(process.env['ELECTRON_RENDERER_URL'])
  } else {
    mainWindow.loadFile(join(__dirname, '../renderer/index.html'))
  }
  
  return mainWindow
}

let mainWindow

// --- Servidor de Descubrimiento UDP ---
const udpServer = dgram.createSocket('udp4')
const DISCOVERY_PORT = 47777

udpServer.on('error', (err) => {
  console.log(`Error en Servidor UDP:\n${err.stack}`)
  udpServer.close()
})

udpServer.on('message', (msg, rinfo) => {
  const message = msg.toString()
  if (message.trim() === 'DISCOVER_PLAYAUDIO_REQUEST') {
    const response = JSON.stringify({
      type: 'DISCOVER_RESPONSE',
      hostname: os.hostname(),
      ip: getLocalIP(),
      port: 47778 // Cambiado de 8080 a 47778 para evitar conflictos
    })
    udpServer.send(response, rinfo.port, rinfo.address, (err) => {
      if (err) console.error('Error enviando respuesta UDP:', err)
      else console.log(`[UDP] Respondido a ${rinfo.address}:${rinfo.port}`)
    })
  }
})

udpServer.bind(DISCOVERY_PORT, () => {
  console.log(`Servidor de Descubrimiento UDP escuchando en puerto ${DISCOVERY_PORT}`)
})
// ----------------------------


// Servidor WebSocket
const wss = new WebSocketServer({ port: 47778 })

function broadcast(data) {
  wss.clients.forEach((client) => {
    if (client.readyState === 1) { 
      client.send(JSON.stringify(data))
    }
  })
}

// Polling de volumen
let lastVolume = 0
let lastMuted = false

setInterval(async () => {
  try {
    const vol = await loudness.getVolume()
    const muted = await loudness.getMuted()
    if (vol !== lastVolume || muted !== lastMuted) {
      lastVolume = vol
      lastMuted = muted
      broadcast({ type: 'STATE_CHANGED', volume: vol, muted: muted })
    }
  } catch {
    // console.error('Error de sondeo:', e)
  }
}, 1000)

// --- Estado de la App (Clientes y Cola) ---
function sendAppStatus() {
  if (mainWindow && !mainWindow.isDestroyed()) {
    const status = {
      connectedClients: wss.clients.size,
      queueSize: currentQueue.length,
      queue: currentQueue, // Cola completa para mostrar en UI
      suggestedTracks: suggestedTracks, // Sugerencias para mostrar/autonomia
      playbackSettings: playbackSettings // Enviar ajustes de reproduccion
    }
    mainWindow.webContents.send('APP_STATUS', status)
  }
}

// --- Dispositivos de Confianza ---
let TRUSTED_FILE = ''

function inicializarRutaConfianza() {
  try {
    TRUSTED_FILE = join(app.getPath('userData'), 'trusted_devices.json')
    console.log('[TRUST] Ruta archivo confianza:', TRUSTED_FILE)
  } catch (e) {
    console.error('[TRUST] Error obteniendo ruta userData:', e)
  }
}

function cargarDispositivosConfianza() {
  if (!TRUSTED_FILE) {
    console.log('[TRUST] Ruta no inicializada, intentando...')
    inicializarRutaConfianza()
  }
  try {
    if (fs.existsSync(TRUSTED_FILE)) {
      const data = JSON.parse(fs.readFileSync(TRUSTED_FILE, 'utf-8'))
      console.log('[TRUST] Dispositivos cargados:', JSON.stringify(data))
      return data
    } else {
      console.log('[TRUST] Archivo no existe aun:', TRUSTED_FILE)
    }
  } catch (e) {
    console.error('[TRUST] Error cargando:', e)
  }
  return []
}

function guardarDispositivosConfianza(lista) {
  if (!TRUSTED_FILE) inicializarRutaConfianza()
  try {
    fs.writeFileSync(TRUSTED_FILE, JSON.stringify(lista, null, 2), 'utf-8')
    console.log('[TRUST] Guardado exitosamente:', JSON.stringify(lista))
  } catch (e) {
    console.error('[TRUST] Error guardando:', e)
  }
}

let trustedDevices = []

// Manejo de Conexiones y Handshake
let pendingPairRequests = new Map() // id -> ws

wss.on('connection', async (ws, req) => {
  const clientTag = req.socket.remoteAddress
  console.log(`[WS] Nueva conexión desde: ${clientTag}`)
  ws.isPaired = false
  
  sendAppStatus() // Actualizar UI con nuevo cliente

  ws.on('close', () => {
    console.log(`[WS] Cliente desconectado: ${clientTag}`)
    sendAppStatus() // Actualizar UI al desconectar
  })

  ws.on('message', async (message) => {
    try {
      const msgString = message.toString()
      console.log(`[WS] Mensaje recibido de ${clientTag}:`, msgString)
      const data = JSON.parse(msgString)

      // 1. Solicitud de Emparejamiento
      if (data.type === 'PAIR_REQUEST') {
        const deviceName = data.deviceName || 'Dispositivo Desconocido'
        console.log(`[TRUST] Verificando dispositivo: '${deviceName}'`)
        console.log(`[TRUST] Lista actual:`, JSON.stringify(trustedDevices))
        
        // Verificar si es dispositivo de confianza
        const esConfianza = trustedDevices.some(d => d.name === deviceName)
        console.log(`[TRUST] Es de confianza: ${esConfianza}`)
        if (esConfianza) {
          console.log(`[WS] Dispositivo de confianza: ${deviceName}. Auto-aceptando.`)
          ws.isPaired = true
          ws.send(JSON.stringify({ type: 'PAIR_ACCEPTED' }))
          if (mainWindow) {
            mainWindow.webContents.send('CLIENT_CONNECTED')
            // Actualizar estado en la UI
            setImmediate(() => {
              if (mainWindow && !mainWindow.isDestroyed()) {
                mainWindow.webContents.send('SET_IP', getLocalIP())
              }
            })
          }
          return
        }

        const deviceId = Math.random().toString(36).substring(7)
        console.log(`[WS] Solicitud de emparejamiento recibida. DeviceID generado: ${deviceId}`)
        pendingPairRequests.set(deviceId, { ws, deviceName })
        
        if (mainWindow) {
          console.log('[WS] Enviando solicitud a UI...')
          mainWindow.webContents.send('PAIR_REQUEST_UI', { 
            deviceName: deviceName,
            deviceId: deviceId
          })
          if (mainWindow.isMinimized()) mainWindow.restore()
          mainWindow.focus()
        } else {
          console.error('[WS] Error: mainWindow no esta disponible para mostrar popup')
        }
        return
      }

      // 2. Comandos de Control (Solo si está emparejado)
      if (!ws.isPaired) {
        // En futuro bloquear, por ahora permitir
      }

      if (data.type === 'SET_VOLUME') {
        await loudness.setVolume(data.value)
        lastVolume = data.value
        broadcast({ type: 'STATE_CHANGED', volume: lastVolume, muted: lastMuted })
      } else if (data.type === 'TOGGLE_MUTE') {
        const currentMute = await loudness.getMuted()
        await loudness.setMuted(!currentMute)
        lastMuted = !currentMute
        broadcast({ type: 'STATE_CHANGED', volume: lastVolume, muted: lastMuted })
      
      // --- Comandos de Musica ---
      } else if (data.type === 'MUSIC_PLAY') {
         if (mainWindow) mainWindow.webContents.send('MUSIC_PLAY', data.url)
         currentTrackUrl = data.url
      } else if (data.type === 'MUSIC_PAUSE') {
         if (mainWindow) mainWindow.webContents.send('MUSIC_PAUSE')
      } else if (data.type === 'SET_MUSIC_VOLUME') {
         if (mainWindow) mainWindow.webContents.send('SET_MUSIC_VOLUME', data.value)
      } else if (data.type === 'MUSIC_SEEK') {
         if (mainWindow) mainWindow.webContents.send('MUSIC_SEEK', data.value)
      
      // --- Gestion de Cola y Desconexion ---
      } else if (data.type === 'SYNC_QUEUE') {
         // Telefono envia cola actual
         currentQueue = data.queue || []
         // console.log(`[QUEUE] Sincronizada: ${currentQueue.length} items`)
         sendAppStatus() // Actualizar UI con nueva cola
      } else if (data.type === 'SYNC_SETTINGS') {
         playbackSettings = {
            repeatMode: data.repeatMode || 'none',
            autoplay: data.autoplay || false
         }
         console.log('[SETTINGS] Sincronizados:', playbackSettings)
      } else if (data.type === 'GET_QUEUE') {
         // Telefono solicita cola al conectar
         ws.send(JSON.stringify({ type: 'RESTORE_QUEUE', queue: currentQueue }))
         console.log(`[QUEUE] Enviada al dispositivo: ${currentQueue.length} items`)
      } else if (data.type === 'SYNC_SUGGESTIONS') {
         suggestedTracks = data.suggestions || []
         console.log(`[SUGGESTIONS] Sincronizadas: ${suggestedTracks.length} items`)
      } else if (data.type === 'DISCONNECT_CLIENT') {
         // Telefono solicita desconexion (opcional, xq el socket close ya lo maneja)
         console.log('[WS] Cliente solicito desconexion')
         ws.close()
      }

    } catch (e) {
      console.error('Error procesando mensaje:', e)
    }
  })
  
  // Enviar estado inicial
  const vol = await loudness.getVolume()
  const muted = await loudness.getMuted()
  ws.send(JSON.stringify({ type: 'STATE_CHANGED', volume: vol, muted: muted }))
})

// Variables globales para la cola y estado
let currentQueue = []
let suggestedTracks = [] // Cola de sugerencias separada
let currentTrackUrl = ''
let playbackSettings = { repeatMode: 'none', autoplay: false }

// IPC para desconectar dispositivo desde UI
ipcMain.on('DISCONNECT_DEVICE', () => {
  console.log('[UI] Solicitud de desconexion de todos los dispositivos')
  
  // 1. Detener musica y limpiar reproductor
  if (mainWindow) {
    mainWindow.webContents.send('MUSIC_PAUSE')
    mainWindow.webContents.send('MUSIC_STOP') // Limpiar video/portada
  }

  // 2. Limpiar cola
  currentQueue = [] 
  
  // 3. Notificar y desconectar clientes
  wss.clients.forEach((client) => {
    if (client.readyState === 1) { // OPEN
      client.send(JSON.stringify({ type: 'FORCE_DISCONNECT' }))
      client.close()
    }
  })
  
  // 4. Actualizar UI
  sendAppStatus()
  if (mainWindow) mainWindow.webContents.send('CLIENT_DISCONNECTED')
  
  console.log('[WS] Todos los clientes desconectados y cola limpia.')
})

// IPC para responder al emparejamiento desde la UI
ipcMain.on('PAIR_RESPONSE', (event, { deviceId, accepted, trusted }) => {
  const pending = pendingPairRequests.get(deviceId)
  if (pending && pending.ws && pending.ws.readyState === 1) {
    if (accepted) {
      pending.ws.isPaired = true
      pending.ws.send(JSON.stringify({ type: 'PAIR_ACCEPTED' }))
      console.log(`Dispositivo ${deviceId} (${pending.deviceName}) aceptado.`)
      
      // Si es de confianza, guardar en la lista
      if (trusted) {
        const yaExiste = trustedDevices.some(d => d.name === pending.deviceName)
        if (!yaExiste) {
          trustedDevices.push({ name: pending.deviceName, date: new Date().toISOString() })
          guardarDispositivosConfianza(trustedDevices)
          console.log(`Dispositivo ${pending.deviceName} agregado como confianza.`)
        }
      }
      
      if (mainWindow) mainWindow.webContents.send('CLIENT_CONNECTED')
      setTimeout(() => mainWindow.minimize(), 2000)

    } else {
      pending.ws.send(JSON.stringify({ type: 'PAIR_REJECTED' }))
      pending.ws.close()
      console.log(`Dispositivo ${deviceId} rechazado.`)
    }
  }
  pendingPairRequests.delete(deviceId)
})

// Progreso del reproductor: renderer -> main -> WebSocket al movil
ipcMain.on('MUSIC_PROGRESS', (event, data) => {
  broadcast({ type: 'MUSIC_PROGRESS', ...data })
})

// Fin de cancion: renderer -> main -> WebSocket al movil
// Fin de cancion: renderer -> main -> WebSocket al movil
ipcMain.on('MUSIC_ENDED', () => {
  // 1. Notificar a clientes conectados (si los hay)
  if (wss.clients.size > 0) {
    broadcast({ type: 'MUSIC_ENDED' })
  } else {
    // 2. Modo Autonomo (Sin clientes): Decidir siguiente cancion
    console.log('[AUTO] Fin de cancion sin clientes. Decidiendo siguiente...')
    
    // Encontrar indice actual
    // Nota: currentTrackUrl puede tener params, limpiar para buscar
    const cleanUrl = (url) => url ? url.replace(/#t=\d+$/, '') : ''
    const currentClean = cleanUrl(currentTrackUrl)
    
    let currentIndex = currentQueue.findIndex(t => cleanUrl(t.url) === currentClean)
    
    // Fallback: buscar por videoId si url falla (dependiendo de consistencia de datos)
    if (currentIndex === -1 && currentTrackUrl) {
       // Intentar buscar match parcial
       currentIndex = currentQueue.findIndex(t => t.url && t.url.includes(currentClean))
    }

    if (currentIndex === -1) {
       console.log('[AUTO] No se encontro track actual en cola. Iniciando desde 0 si existe.')
       currentIndex = -1 // Para que next sea 0
    }

    let nextIndex = -1

    // Logica Repeat
    if (playbackSettings.repeatMode === 'single') {
       nextIndex = currentIndex // Repetir actual
       if (currentIndex === -1 && currentQueue.length > 0) nextIndex = 0
    } else {
       // 'none' o 'all' implicito (avanzar)
       nextIndex = currentIndex + 1
       
       // Loop 'all'
       if (nextIndex >= currentQueue.length) {
          if (playbackSettings.repeatMode === 'all') {
             nextIndex = 0
          } else {
             nextIndex = -1 // Fin de cola
          }
       }
    }

    if (nextIndex >= 0 && nextIndex < currentQueue.length) {
       const nextTrack = currentQueue[nextIndex]
       console.log(`[AUTO] Reproduciendo siguiente: ${nextIndex} - ${nextTrack.title}`)
       currentTrackUrl = nextTrack.url
       if (mainWindow) mainWindow.webContents.send('MUSIC_PLAY', nextTrack.url)
    } else {
       // Fin de la cola principal. Verificar Autoplay.
       if (playbackSettings.autoplay) {
          if (suggestedTracks.length > 0) {
             const suggestion = suggestedTracks.shift() // Tomar la primera sugerencia
             console.log(`[AUTO] Autoplay activado. Usando sugerencia: ${suggestion.title}`)
             
             // Agregar a la cola para mantener historial y consistencia visual
             currentQueue.push(suggestion)
             
             // Reproducir
             currentTrackUrl = suggestion.url
             if (mainWindow) mainWindow.webContents.send('MUSIC_PLAY', suggestion.url)
             
             // Actualizar UI con nueva cola
             sendAppStatus()
          } else {
             console.log('[AUTO] Autoplay activado pero NO hay sugerencias disponibles.')
          }
       } else {
          console.log('[AUTO] Fin de la cola y Autoplay desactivado. Deteniendo.')
       }
    }
  }
})

// Obtener lista de dispositivos de confianza
ipcMain.handle('GET_TRUSTED_DEVICES', () => {
  return trustedDevices
})

// Eliminar un dispositivo de confianza por nombre
ipcMain.handle('REMOVE_TRUSTED_DEVICE', (event, deviceName) => {
  trustedDevices = trustedDevices.filter((d) => d.name !== deviceName)
  guardarDispositivosConfianza(trustedDevices)
  console.log(`[TRUST] Dispositivo eliminado: ${deviceName}`)
  return trustedDevices
})

ipcMain.on('MINIMIZE_APP', () => {
  if (mainWindow) mainWindow.minimize()
})

ipcMain.on('TOGGLE_MAXIMIZE_APP', () => {
  if (mainWindow) {
    if (mainWindow.isMaximized()) {
      mainWindow.unmaximize()
    } else {
      mainWindow.maximize()
    }
  }
})

ipcMain.on('CLOSE_APP', () => {
  if (mainWindow) mainWindow.close()
})

app.whenReady().then(() => {
  electronApp.setAppUserModelId('com.electron')
  // Inicializar ruta y cargar dispositivos de confianza
  inicializarRutaConfianza()
  trustedDevices = cargarDispositivosConfianza()
  console.log(`[TRUST] Dispositivos de confianza al iniciar: ${trustedDevices.length}`, JSON.stringify(trustedDevices))

  app.on('browser-window-created', (_, window) => {
    optimizer.watchWindowShortcuts(window)
  })

  mainWindow = createWindow()

  app.on('activate', function () {
    if (BrowserWindow.getAllWindows().length === 0) createWindow()
  })
})

app.on('window-all-closed', () => {
  if (process.platform !== 'darwin') {
    app.quit()
  }
})