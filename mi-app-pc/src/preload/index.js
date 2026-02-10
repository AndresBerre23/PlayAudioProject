import { contextBridge, ipcRenderer } from 'electron'

contextBridge.exposeInMainWorld('electron', {
  process: { versions: process.versions },
  // Methods to send to Main
  pairResponse: (deviceId, accepted) => ipcRenderer.send('PAIR_RESPONSE', { deviceId, accepted }),
  minimizeApp: () => ipcRenderer.send('MINIMIZE_APP'),
  toggleMaximizeApp: () => ipcRenderer.send('TOGGLE_MAXIMIZE_APP'),
  closeApp: () => ipcRenderer.send('CLOSE_APP'),

  // Methods to listen from Main
  onSetIp: (callback) => {
    const listener = (_, ip) => callback(ip)
    ipcRenderer.on('SET_IP', listener)
    return () => ipcRenderer.removeListener('SET_IP', listener)
  },
  onPairRequest: (callback) => {
    const listener = (_, data) => callback(data)
    ipcRenderer.on('PAIR_REQUEST_UI', listener)
    return () => ipcRenderer.removeListener('PAIR_REQUEST_UI', listener)
  },
  onClientConnected: (callback) => {
    const listener = () => callback()
    ipcRenderer.on('CLIENT_CONNECTED', listener)
    return () => ipcRenderer.removeListener('CLIENT_CONNECTED', listener)
  },
  
  // Music controls (if needed for UI feedback)
  onMusicPlay: (callback) => {
    const listener = (_, url) => callback(url)
    ipcRenderer.on('MUSIC_PLAY', listener)
    return () => ipcRenderer.removeListener('MUSIC_PLAY', listener)
  },
  onMusicPause: (callback) => {
    const listener = () => callback()
    ipcRenderer.on('MUSIC_PAUSE', listener)
    return () => ipcRenderer.removeListener('MUSIC_PAUSE', listener)
  },
  onSetMusicVolume: (callback) => {
    const listener = (_, val) => callback(val)
    ipcRenderer.on('SET_MUSIC_VOLUME', listener)
    return () => ipcRenderer.removeListener('SET_MUSIC_VOLUME', listener)
  },
})
