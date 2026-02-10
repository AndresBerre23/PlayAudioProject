import { app, shell, BrowserWindow, ipcMain } from 'electron'
import { join } from 'path'
import { electronApp, optimizer, is } from '@electron-toolkit/utils'
import icon from '../../resources/icon.png?asset'
import { WebSocketServer } from 'ws'
import loudness from 'loudness'
import os from 'os'

function getLocalIP() {
  const interfaces = os.networkInterfaces();
  for (const name of Object.keys(interfaces)) {
    for (const iface of interfaces[name]) {
      if (iface.family === 'IPv4' && !iface.internal) {
        return iface.address;
      }
    }
  }
  return '127.0.0.1';
}

function createWindow() {
  const mainWindow = new BrowserWindow({
    width: 400,
    height: 300,
    show: false,
    frame: false, // Sin bordes para estilo gamer
    transparent: true, // Fondo transparente para esquinas redondeadas personalizadas
    alwaysOnTop: true,
    autoHideMenuBar: true,
    ...(process.platform === 'linux' ? { icon } : {}),
    webPreferences: {
      preload: join(__dirname, '../preload/index.js'),
      sandbox: false
    }
  })

  mainWindow.on('ready-to-show', () => {
    mainWindow.show()
    mainWindow.webContents.send('SET_IP', getLocalIP());
  })

  if (is.dev && process.env['ELECTRON_RENDERER_URL']) {
    mainWindow.loadURL(process.env['ELECTRON_RENDERER_URL'])
  } else {
    mainWindow.loadFile(join(__dirname, '../renderer/index.html'))
  }
  
  return mainWindow;
}

let mainWindow;

// Servidor WebSocket
const wss = new WebSocketServer({ port: 8080 });

function broadcast(data) {
  wss.clients.forEach((client) => {
    if (client.readyState === 1) { // WebSocket.OPEN
      client.send(JSON.stringify(data));
    }
  });
}

// Polling para mantener sincronizado el volumen si se cambia desde la PC
let lastVolume = 0;
let lastMuted = false;

setInterval(async () => {
  try {
    const vol = await loudness.getVolume();
    const muted = await loudness.getMuted();
    if (vol !== lastVolume || muted !== lastMuted) {
      lastVolume = vol;
      lastMuted = muted;
      broadcast({ type: 'STATE_CHANGED', volume: vol, muted: muted });
    }
  } catch (e) {
    console.error('Error polling volume:', e);
  }
}, 1000); // Revisar cada segundo

wss.on('connection', async (ws) => {
  console.log('Cliente conectado');
  
  if (mainWindow) {
    mainWindow.webContents.send('CLIENT_CONNECTED');
    setTimeout(() => mainWindow.minimize(), 2000); // Minimizar después de 2 seg
  }
  
  // Enviar estado inicial
  try {
    const vol = await loudness.getVolume();
    const muted = await loudness.getMuted();
    ws.send(JSON.stringify({ type: 'STATE_CHANGED', volume: vol, muted: muted }));
  } catch (e) {
    console.error('Error getting initial state:', e);
  }

  ws.on('message', async (message) => {
    try {
      const data = JSON.parse(message);
      if (data.type === 'SET_VOLUME') {
        await loudness.setVolume(data.value);
        // El polling se encargará de notificar el cambio, o podemos forzarlo:
        lastVolume = data.value;
        broadcast({ type: 'STATE_CHANGED', volume: lastVolume, muted: lastMuted });
      } else if (data.type === 'TOGGLE_MUTE') {
        const currentMute = await loudness.getMuted();
        await loudness.setMuted(!currentMute);
        lastMuted = !currentMute;
        broadcast({ type: 'STATE_CHANGED', volume: lastVolume, muted: lastMuted });
      }
    } catch (e) {
      console.error('Error processing message:', e);
    }
  });
});

app.whenReady().then(() => {
  electronApp.setAppUserModelId('com.electron')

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