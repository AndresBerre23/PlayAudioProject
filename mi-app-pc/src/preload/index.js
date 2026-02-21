import { contextBridge, ipcRenderer } from 'electron'

contextBridge.exposeInMainWorld('electron', {
  process: { versions: process.versions },
  // Metodos para enviar al Main
  pairResponse: (deviceId, accepted, trusted = false) => ipcRenderer.send('PAIR_RESPONSE', { deviceId, accepted, trusted }),
  minimizeApp: () => ipcRenderer.send('MINIMIZE_APP'),
  toggleMaximizeApp: () => ipcRenderer.send('TOGGLE_MAXIMIZE_APP'),
  closeApp: () => ipcRenderer.send('CLOSE_APP'),
  // Enviar progreso del reproductor al main
  sendMusicProgress: (data) => ipcRenderer.send('MUSIC_PROGRESS', data),
  // Enviar evento de fin de cancion
  sendMusicEnded: () => ipcRenderer.send('MUSIC_ENDED'),
  // Enviar error de reproduccion (video restringido)
  sendMusicError: (videoId) => ipcRenderer.send('MUSIC_ERROR', videoId),
  // Dispositivos de confianza
  getTrustedDevices: () => ipcRenderer.invoke('GET_TRUSTED_DEVICES'),
  removeTrustedDevice: (name) => ipcRenderer.invoke('REMOVE_TRUSTED_DEVICE', name),
  disconnectDevice: () => ipcRenderer.send('DISCONNECT_DEVICE'),

  // Listeners desde Main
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
  onMusicStop: (callback) => {
    const listener = () => callback()
    ipcRenderer.on('MUSIC_STOP', listener)
    return () => ipcRenderer.removeListener('MUSIC_STOP', listener)
  },
  onSetMusicVolume: (callback) => {
    const listener = (_, val) => callback(val)
    ipcRenderer.on('SET_MUSIC_VOLUME', listener)
    return () => ipcRenderer.removeListener('SET_MUSIC_VOLUME', listener)
  },
  onMusicSeek: (callback) => {
    const listener = (_, val) => callback(val)
    ipcRenderer.on('MUSIC_SEEK', listener)
    return () => ipcRenderer.removeListener('MUSIC_SEEK', listener)
  },
  onAppMinimize: (callback) => {
    const listener = () => callback()
    ipcRenderer.on('APP_MINIMIZED', listener)
    return () => ipcRenderer.removeListener('APP_MINIMIZED', listener)
  },
  onAppRestore: (callback) => {
    const listener = () => callback()
    ipcRenderer.on('APP_RESTORED', listener)
    return () => ipcRenderer.removeListener('APP_RESTORED', listener)
  },
  onAppStatus: (callback) => {
    const listener = (_, status) => callback(status)
    ipcRenderer.on('APP_STATUS', listener)
    return () => ipcRenderer.removeListener('APP_STATUS', listener)
  },
  onRequestProgress: (callback) => {
    const listener = () => callback()
    ipcRenderer.on('REQUEST_PROGRESS', listener)
    return () => ipcRenderer.removeListener('REQUEST_PROGRESS', listener)
  },
  onPlaybackSettings: (callback) => {
    const listener = (_, settings) => callback(settings)
    ipcRenderer.on('PLAYBACK_SETTINGS', listener)
    return () => ipcRenderer.removeListener('PLAYBACK_SETTINGS', listener)
  },
})

