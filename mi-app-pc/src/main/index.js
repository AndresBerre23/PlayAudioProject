import { app, BrowserWindow, ipcMain, protocol, net } from 'electron'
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



// --- VARIABLES GLOBALES ---
let mainWindow
let trustedDevices = []
let currentQueue = []
let suggestedTracks = []
let currentTrackUrl = ''
let playbackSettings = { 
  repeatMode: 'none', 
  autoplay: false,
  audioQuality: 1,
  skipSilence: false,
  mixMode: false,
  mixTransitionDuration: 5,
  equalizerBands: [0,0,0,0,0,0,0,0,0,0]
}
let TRUSTED_FILE = ''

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

function inicializarRutaConfianza() {
  try {
    TRUSTED_FILE = join(app.getPath('userData'), 'trusted_devices.json')
    // logToFile(`[TRUST] Ruta archivo confianza: ${TRUSTED_FILE}`)
  } catch (e) {
    console.error(`[TRUST] Error obteniendo ruta userData: ${e.message}`)
  }
}

function cargarDispositivosConfianza() {
  if (!TRUSTED_FILE) inicializarRutaConfianza()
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
  if (!TRUSTED_FILE) inicializarRutaConfianza()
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
    win.maximize()
    win.show()
    win.webContents.send('SET_IP', getLocalIP())
  })

  // Detectar minimizacion
  win.on('minimize', () => win.webContents.send('APP_MINIMIZED'))
  win.on('restore', () => win.webContents.send('APP_RESTORED'))

  return win
}

// --- APP READY ---
app.whenReady().then(() => {
  electronApp.setAppUserModelId('com.electron')
  
  inicializarRutaConfianza()
  trustedDevices = cargarDispositivosConfianza()
  console.log(`Dispositivos cargados: ${trustedDevices.length}`)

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

app.on('window-all-closed', () => {
  if (process.platform !== 'darwin') {
    app.quit()
  }
})

// --- SERVIDORES UDP / WS / IPC ---

// UDP Discovery
const udpServer = dgram.createSocket('udp4')
const DISCOVERY_PORT = 47777

udpServer.on('error', (err) => {
  console.error(`Error UDP: ${err.message}`)
  udpServer.close()
})

udpServer.on('message', (msg, rinfo) => {
  const message = msg.toString()
  if (message.trim() === 'DISCOVER_PLAYAUDIO_REQUEST') {
    const response = JSON.stringify({
      type: 'DISCOVER_RESPONSE',
      hostname: os.hostname(),
      ip: getLocalIP(),
      port: 47778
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
const wss = new WebSocketServer({ port: 47778 })

function broadcast(data) {
  wss.clients.forEach((client) => {
    if (client.readyState === 1) client.send(JSON.stringify(data))
  })
}

function sendAppStatus() {
  if (mainWindow && !mainWindow.isDestroyed()) {
    const status = {
      connectedClients: wss.clients.size,
      queueSize: currentQueue.length,
      queue: currentQueue,
      suggestedTracks: suggestedTracks,
      playbackSettings: playbackSettings
    }
    mainWindow.webContents.send('APP_STATUS', status)
  }
}

// WebSocket Logic
let pendingPairRequests = new Map()

wss.on('connection', async (ws) => {
  ws.isPaired = false
  sendAppStatus()

  ws.on('close', () => sendAppStatus())

  ws.on('message', async (message) => {
    try {
      const msgString = message.toString()
      const data = JSON.parse(msgString)

      if (data.type === 'PAIR_REQUEST') {
        const deviceName = data.deviceName || 'Dispositivo Desconocido'
        const esConfianza = trustedDevices.some(d => d.name === deviceName)
        
        if (esConfianza) {
          ws.isPaired = true
          ws.send(JSON.stringify({ type: 'PAIR_ACCEPTED' }))
          if (mainWindow) {
            mainWindow.webContents.send('CLIENT_CONNECTED')
            setImmediate(() => {
              if (mainWindow && !mainWindow.isDestroyed()) {
                 mainWindow.webContents.send('SET_IP', getLocalIP())
              }
            })
          }
          return
        }

        const deviceId = Math.random().toString(36).substring(7)
        pendingPairRequests.set(deviceId, { ws, deviceName })
        if (mainWindow) {
          mainWindow.webContents.send('PAIR_REQUEST_UI', { deviceName, deviceId })
          if (mainWindow.isMinimized()) mainWindow.restore()
          mainWindow.focus()
        }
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
             repeatMode: data.repeatMode || 'none',
             autoplay: data.autoplay || false
          }
       } else if (data.type === 'SYNC_PLAYBACK_SETTINGS') {
          playbackSettings = {
             ...playbackSettings,
             audioQuality: data.audioQuality || 1,
             skipSilence: data.skipSilence || false,
             mixMode: data.mixMode || false,
             mixTransitionDuration: data.mixTransitionDuration || 5,
             equalizerBands: data.equalizerBands || [0,0,0,0,0,0,0,0,0,0]
          }
          // Enviar al renderer
          if (mainWindow) mainWindow.webContents.send('PLAYBACK_SETTINGS', playbackSettings)
          sendAppStatus()
       } else if (data.type === 'GET_QUEUE') {
         ws.send(JSON.stringify({ type: 'RESTORE_QUEUE', queue: currentQueue }))
      } else if (data.type === 'SYNC_SUGGESTIONS') {
         suggestedTracks = data.suggestions || []
      } else if (data.type === 'GET_CURRENT_STATE') {
         // El movil solicita el estado actual: pedirle al renderer que envie un MUSIC_PROGRESS inmediato
         if (mainWindow) mainWindow.webContents.send('REQUEST_PROGRESS')
      } else if (data.type === 'DISCONNECT_CLIENT') {
         ws.close()
      }
    } catch (e) {
      console.error(`WS Message Error: ${e.message}`)
    }
  })
  
  try {
    const vol = await loudness.getVolume()
    const muted = await loudness.getMuted()
    ws.send(JSON.stringify({ type: 'STATE_CHANGED', volume: vol, muted: muted }))
  } catch (e) {}
})

// Polling Volumen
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
  } catch {}
}, 1000)

// --- IPC HANDLERS ---

ipcMain.on('DISCONNECT_DEVICE', () => {
  if (mainWindow) {
    mainWindow.webContents.send('MUSIC_PAUSE')
    mainWindow.webContents.send('MUSIC_STOP')
  }
  currentQueue = [] 
  wss.clients.forEach((client) => {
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
      pending.ws.isPaired = true
      pending.ws.send(JSON.stringify({ type: 'PAIR_ACCEPTED' }))
      if (trusted) {
        const yaExiste = trustedDevices.some(d => d.name === pending.deviceName)
        if (!yaExiste) {
          trustedDevices.push({ name: pending.deviceName, date: new Date().toISOString() })
          guardarDispositivosConfianza(trustedDevices)
        }
      }
      if (mainWindow) mainWindow.webContents.send('CLIENT_CONNECTED')
    } else {
      pending.ws.send(JSON.stringify({ type: 'PAIR_REJECTED' }))
      pending.ws.close()
    }
  }
  pendingPairRequests.delete(deviceId)
})

ipcMain.on('MUSIC_PROGRESS', (event, data) => {
  broadcast({ type: 'MUSIC_PROGRESS', ...data })
})

ipcMain.on('MUSIC_ENDED', () => {
  if (wss.clients.size > 0) {
    broadcast({ type: 'MUSIC_ENDED' })
  } else {
    // Modo Autonomo
    const cleanUrl = (url) => url ? url.replace(/#t=\d+$/, '') : ''
    const currentClean = cleanUrl(currentTrackUrl)
    let currentIndex = currentQueue.findIndex(t => cleanUrl(t.url) === currentClean)
    
    if (currentIndex === -1 && currentTrackUrl) {
       currentIndex = currentQueue.findIndex(t => t.url && t.url.includes(currentClean))
    }
    if (currentIndex === -1) currentIndex = -1

    let nextIndex = -1
    if (playbackSettings.repeatMode === 'single') {
       nextIndex = currentIndex
       if (currentIndex === -1 && currentQueue.length > 0) nextIndex = 0
    } else {
       nextIndex = currentIndex + 1
       if (nextIndex >= currentQueue.length) {
          if (playbackSettings.repeatMode === 'all') {
             nextIndex = 0
          } else {
             nextIndex = -1
          }
       }
    }

    if (nextIndex >= 0 && nextIndex < currentQueue.length) {
       const nextTrack = currentQueue[nextIndex]
       currentTrackUrl = nextTrack.url
       if (mainWindow) mainWindow.webContents.send('MUSIC_PLAY', nextTrack.url)
    } else {
       if (playbackSettings.autoplay && suggestedTracks.length > 0) {
          const suggestion = suggestedTracks.shift()
          currentQueue.push(suggestion)
          currentTrackUrl = suggestion.url
          if (mainWindow) mainWindow.webContents.send('MUSIC_PLAY', suggestion.url)
          sendAppStatus()
       }
    }
  }
})

// Video no reproducible: remover de cola y avanzar
ipcMain.on('MUSIC_ERROR', (event, videoId) => {
  // Remover video fallido de la cola del PC
  currentQueue = currentQueue.filter(t => !t.url.includes(videoId))
  
  // Notificar al movil para que remueva el video
  broadcast({ type: 'MUSIC_ERROR', videoId: videoId })
  
  // Avanzar a la siguiente cancion
  if (currentQueue.length > 0) {
    const cleanUrl = (url) => url ? url.replace(/#t=\d+$/, '') : ''
    const currentClean = cleanUrl(currentTrackUrl)
    let currentIndex = currentQueue.findIndex(t => cleanUrl(t.url) === currentClean)
    
    let nextIndex = currentIndex >= 0 ? currentIndex : 0
    if (nextIndex < currentQueue.length) {
      const nextTrack = currentQueue[nextIndex]
      currentTrackUrl = nextTrack.url
      if (mainWindow) mainWindow.webContents.send('MUSIC_PLAY', nextTrack.url)
    }
  }
  sendAppStatus()
})

ipcMain.handle('GET_TRUSTED_DEVICES', () => trustedDevices)
ipcMain.handle('REMOVE_TRUSTED_DEVICE', (event, deviceName) => {
  trustedDevices = trustedDevices.filter((d) => d.name !== deviceName)
  guardarDispositivosConfianza(trustedDevices)
  return trustedDevices
})

ipcMain.on('MINIMIZE_APP', () => {
  if (mainWindow) mainWindow.minimize()
})

ipcMain.on('CLOSE_APP', () => {
  if (mainWindow) mainWindow.close()
})