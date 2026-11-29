import { contextBridge, ipcRenderer } from 'electron'

contextBridge.exposeInMainWorld('electron', {
  process: { versions: process.versions },
  /* Metodos para enviar al Main */
  pairResponse: (deviceId, accepted, trusted = false) => ipcRenderer.send('PAIR_RESPONSE', { deviceId, accepted, trusted }),
  minimizeApp: () => ipcRenderer.send('MINIMIZE_APP'),
  toggleMaximizeApp: () => ipcRenderer.send('TOGGLE_MAXIMIZE_APP'),
  closeApp: () => ipcRenderer.send('CLOSE_APP'),
  /* Enviar progreso del reproductor */
  sendMusicProgress: (data) => ipcRenderer.send('MUSIC_PROGRESS', data),
  /* Enviar fin de cancion */
  sendMusicEnded: () => ipcRenderer.send('MUSIC_ENDED'),
  /* Enviar error de reproduccion */
  sendMusicError: (videoId) => ipcRenderer.send('MUSIC_ERROR', videoId),
  /* Dispositivos de confianza */
  getTrustedDevices: () => ipcRenderer.invoke('GET_TRUSTED_DEVICES'),
  removeTrustedDevice: (name) => ipcRenderer.invoke('REMOVE_TRUSTED_DEVICE', name),
  /* Datos del QR de emparejamiento (ip, puerto, codigo de un solo uso) */
  getDatosEmparejamiento: () => ipcRenderer.invoke('GET_DATOS_EMPAREJAMIENTO'),
  onDatosEmparejamiento: (callback) => {
    const listener = (_, datos) => callback(datos)
    ipcRenderer.on('DATOS_EMPAREJAMIENTO', listener)
    return () => ipcRenderer.removeListener('DATOS_EMPAREJAMIENTO', listener)
  },
  disconnectDevice: () => ipcRenderer.send('DISCONNECT_DEVICE'),

  /* Busqueda YouTube via proceso main (sin CORS) */
  buscarYoutube: (query) => ipcRenderer.invoke('BUSCAR_YOUTUBE', query),

  /* Comandos de control desde la PC */
  pcReproducir: (track) => ipcRenderer.send('PC_REPRODUCIR', track),
  pcAgregarCola: (track) => ipcRenderer.send('PC_AGREGAR_COLA', track),
  pcEliminarCola: (idx) => ipcRenderer.send('PC_ELIMINAR_COLA', idx),
  pcLimpiarCola: () => ipcRenderer.send('PC_LIMPIAR_COLA'),
  pcSiguiente: () => ipcRenderer.send('PC_SIGUIENTE'),
  pcAnterior: () => ipcRenderer.send('PC_ANTERIOR'),
  pcAlternarRepeticion: (modo) => ipcRenderer.send('PC_REPETICION', modo),
  pcToggleAutoplay: () => ipcRenderer.send('PC_TOGGLE_AUTOPLAY'),
  pcRecargarSugeridas: () => ipcRenderer.send('PC_RECARGAR_SUGERIDAS'),
  setPlaybackSettings: (settings) => ipcRenderer.send('SET_PLAYBACK_SETTINGS_FROM_PC', settings),

  /* Listeners desde Main */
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
  onClientDisconnected: (callback) => {
    const listener = () => callback()
    ipcRenderer.on('CLIENT_DISCONNECTED', listener)
    return () => ipcRenderer.removeListener('CLIENT_DISCONNECTED', listener)
  },
  onMusicPlay: (callback) => {
    const listener = (_, url) => callback(url)
    ipcRenderer.on('MUSIC_PLAY', listener)
    return () => ipcRenderer.removeListener('MUSIC_PLAY', listener)
  },
  onMusicResume: (callback) => {
    const listener = () => callback()
    ipcRenderer.on('MUSIC_RESUME', listener)
    return () => ipcRenderer.removeListener('MUSIC_RESUME', listener)
  },
  /* Atajos globales y bandeja (FEAT-03) */
  onAlternarReproduccion: (callback) => {
    const listener = () => callback()
    ipcRenderer.on('ALTERNAR_REPRODUCCION', listener)
    return () => ipcRenderer.removeListener('ALTERNAR_REPRODUCCION', listener)
  },
  onCambiarVolumenMusica: (callback) => {
    const listener = (_, delta) => callback(delta)
    ipcRenderer.on('CAMBIAR_VOLUMEN_MUSICA', listener)
    return () => ipcRenderer.removeListener('CAMBIAR_VOLUMEN_MUSICA', listener)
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
  // Listener para reproduccion con crossfade (mixMode activo)
  onMusicPlayWithCrossfade: (callback) => {
    const listener = (_, url) => callback(url)
    ipcRenderer.on('MUSIC_PLAY_WITH_CROSSFADE', listener)
    return () => ipcRenderer.removeListener('MUSIC_PLAY_WITH_CROSSFADE', listener)
  },
})
