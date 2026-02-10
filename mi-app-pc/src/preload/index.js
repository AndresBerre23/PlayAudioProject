import { contextBridge, ipcRenderer } from 'electron'

contextBridge.exposeInMainWorld('electron', {
  process: { versions: process.versions },
  // Methods to send to Main
  pairResponse: (deviceId, accepted) => ipcRenderer.send('PAIR_RESPONSE', { deviceId, accepted }),
  minimizeApp: () => ipcRenderer.send('MINIMIZE_APP'),
  toggleMaximizeApp: () => ipcRenderer.send('TOGGLE_MAXIMIZE_APP'),
  closeApp: () => ipcRenderer.send('CLOSE_APP'),

  // Methods to listen from Main
  onSetIp: (callback) => ipcRenderer.on('SET_IP', (_, ip) => callback(ip)),
  onPairRequest: (callback) => ipcRenderer.on('PAIR_REQUEST_UI', (_, data) => callback(data)),
  onClientConnected: (callback) => ipcRenderer.on('CLIENT_CONNECTED', () => callback()),
  
  // Music controls (if needed for UI feedback)
  onMusicPlay: (callback) => ipcRenderer.on('MUSIC_PLAY', (_, url) => callback(url)),
  onMusicPause: (callback) => ipcRenderer.on('MUSIC_PAUSE', () => callback()),
  onSetMusicVolume: (callback) => ipcRenderer.on('SET_MUSIC_VOLUME', (_, val) => callback(val)),
})
