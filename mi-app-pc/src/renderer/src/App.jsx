import { useEffect, useState, useCallback } from 'react'
import Reproductor from './components/Reproductor'
import VentanaEstadoFlotante from './components/VentanaEstadoFlotante'
import VentanaAjustesFlotante from './components/VentanaAjustesFlotante'
import BuscadorYoutube from './components/BuscadorYoutube'
import BarraReproduccion from './components/BarraReproduccion'
import PanelCola from './components/PanelCola'
import logoIcon from './assets/logo_icon.png'

function App() {
  const [ip, setIp] = useState('Obteniendo IP...')
  const [status, setStatus] = useState('Esperando conexion...')
  const [musicUrl, setMusicUrl] = useState(null)
  const [isPlaying, setIsPlaying] = useState(false)
  const [volume, setVolume] = useState(50)

  /* Modal emparejamiento */
  const [showModal, setShowModal] = useState(false)
  const [pairingData, setPairingData] = useState(null)

  /* Modal dispositivos de confianza */
  const [showTrustedModal, setShowTrustedModal] = useState(false)
  const [trustedList, setTrustedList] = useState([])

  /* Modo optimizado (minimizado) */
  const [isMinimized, setIsMinimized] = useState(false)

  /* Estado general (clientes, cola) */
  const [appStatus, setAppStatus] = useState({ connectedClients: 0, queueSize: 0, queue: [], suggestedTracks: [] })

  /* Video fondo */
  const [videoFondoActivo, setVideoFondoActivo] = useState(false)
  const [currentVideoId, setCurrentVideoId] = useState(null)

  /* Cola local (la que controla la PC directamente) */
  const [colaLocal, setColaLocal] = useState([])

  /* Progreso actual para la BarraReproduccion */
  const [progreso, setProgreso] = useState({ currentTime: 0, duration: 0, title: '', thumbnail: '', isPlaying: false })

  /* Modo de repeticion: none | all | single */
  const [repeticion, setRepeticion] = useState('none')

  /* Seek pedido desde la BarraReproduccion */
  const [seekTiempo, setSeekTiempo] = useState(null)

  /* Panel de cola visible */
  const [colaVisible, setColaVisible] = useState(false)

  /* Cola activa: si hay movil conectado usamos la cola del movil, sino la local */
  const colaActiva = appStatus.connectedClients > 0 ? (appStatus.queue || []) : colaLocal

  useEffect(() => {
    const cleanups = []

    if (window.electron?.onSetIp) {
      cleanups.push(window.electron.onSetIp((newIp) => setIp(newIp)))
    }

    if (window.electron?.onClientConnected) {
      cleanups.push(window.electron.onClientConnected(() => setStatus('Dispositivo Conectado')))
    }

    if (window.electron?.onPairRequest) {
      cleanups.push(window.electron.onPairRequest((data) => { setPairingData(data); setShowModal(true) }))
    }

    if (window.electron?.onMusicPlay) {
      cleanups.push(window.electron.onMusicPlay((url) => {
        setMusicUrl(String(url).trim() + '#t=' + Date.now())
        setIsPlaying(true)
      }))
    }

    if (window.electron?.onMusicPause) {
      cleanups.push(window.electron.onMusicPause(() => setIsPlaying(false)))
    }

    if (window.electron?.onSetMusicVolume) {
      cleanups.push(window.electron.onSetMusicVolume((vol) => setVolume(vol)))
    }

    if (window.electron?.onAppMinimize) {
      cleanups.push(window.electron.onAppMinimize(() => setIsMinimized(true)))
    }

    if (window.electron?.onAppRestore) {
      cleanups.push(window.electron.onAppRestore(() => setIsMinimized(false)))
    }

    if (window.electron?.onAppStatus) {
      cleanups.push(window.electron.onAppStatus((newStatus) => {
        setAppStatus(newStatus)
        /* Sincronizar modo repeticion desde el movil */
        if (newStatus.playbackSettings?.repeatMode) {
          setRepeticion(newStatus.playbackSettings.repeatMode)
        }
      }))
    }

    if (window.electron?.onMusicStop) {
      cleanups.push(window.electron.onMusicStop(() => { setMusicUrl(null); setIsPlaying(false) }))
    }

    return () => cleanups.forEach(c => c && c())
  }, [])

  const handlePairResponse = (accept, trusted = false) => {
    if (pairingData) window.electron.pairResponse(pairingData.deviceId, accept, trusted)
    setShowModal(false)
    setPairingData(null)
  }

  const cargarDispositivosConfianza = async () => {
    if (window.electron?.getTrustedDevices) {
      const lista = await window.electron.getTrustedDevices()
      setTrustedList(lista || [])
      setShowTrustedModal(true)
    }
  }

  const eliminarDispositivoConfianza = async (name) => {
    if (window.electron?.removeTrustedDevice) {
      const lista = await window.electron.removeTrustedDevice(name)
      setTrustedList(lista || [])
    }
  }

  /* --- Controles de reproduccion desde la PC --- */

  /* Reproducir un track directamente */
  const reproducirTrack = useCallback((track) => {
    /* Si hay movil conectado, enviar al main para que lo distribuya */
    if (window.electron?.pcReproducir) {
      window.electron.pcReproducir(track)
    } else {
      /* Sin movil: control local */
      setMusicUrl(track.url + '#t=' + Date.now())
      setIsPlaying(true)
      /* Agregar o mover al frente de la cola local */
      setColaLocal(prev => {
        const sinDuplicado = prev.filter(t => t.videoId !== track.videoId)
        return [track, ...sinDuplicado]
      })
    }
  }, [])

  /* Agregar a la cola */
  const agregarACola = useCallback((track) => {
    if (window.electron?.pcAgregarCola) {
      window.electron.pcAgregarCola(track)
    } else {
      setColaLocal(prev => {
        if (prev.find(t => t.videoId === track.videoId)) return prev
        return [...prev, track]
      })
    }
  }, [])

  /* Eliminar de la cola local */
  const eliminarDeCola = useCallback((idx) => {
    if (window.electron?.pcEliminarCola) {
      window.electron.pcEliminarCola(idx)
    } else {
      setColaLocal(prev => prev.filter((_, i) => i !== idx))
    }
  }, [])

  /* Limpiar toda la cola local y remota */
  const limpiarCola = useCallback(() => {
    if (window.electron?.pcLimpiarCola) {
      window.electron.pcLimpiarCola()
    } else {
      setColaLocal([])
    }
  }, [])

  /* Toggle play/pause */
  const alternarReproduccion = useCallback(() => {
    if (window.electron?.pcAlternarReproduccion) {
      window.electron.pcAlternarReproduccion()
    } else {
      setIsPlaying(prev => !prev)
    }
  }, [])

  /* Skip siguiente */
  const irASiguiente = useCallback(() => {
    if (window.electron?.pcSiguiente) {
      window.electron.pcSiguiente()
    } else {
      const cola = colaLocal
      if (!cola.length) return
      const urlLimpia = musicUrl?.replace(/#t=\d+$/, '') || ''
      const idx = cola.findIndex(t => t.url === urlLimpia)
      const siguiente = cola[idx + 1]
      if (siguiente) {
        setMusicUrl(siguiente.url + '#t=' + Date.now())
        setIsPlaying(true)
      }
    }
  }, [colaLocal, musicUrl])

  /* Skip anterior */
  const irAAnterior = useCallback(() => {
    if (window.electron?.pcAnterior) {
      window.electron.pcAnterior()
    } else {
      const cola = colaLocal
      if (!cola.length) return
      const urlLimpia = musicUrl?.replace(/#t=\d+$/, '') || ''
      const idx = cola.findIndex(t => t.url === urlLimpia)
      const anterior = cola[idx - 1]
      if (anterior) {
        setMusicUrl(anterior.url + '#t=' + Date.now())
        setIsPlaying(true)
      }
    }
  }, [colaLocal, musicUrl])

  /* Ciclar modo de repeticion */
  const cambiarRepeticion = useCallback(() => {
    setRepeticion(prev => {
      const modos = ['none', 'all', 'single']
      const siguiente = modos[(modos.indexOf(prev) + 1) % modos.length]
      if (window.electron?.pcAlternarRepeticion) window.electron.pcAlternarRepeticion(siguiente)
      return siguiente
    })
  }, [])

  /* Cancion actual para la BarraReproduccion */
  const cancionActual = colaActiva.find(t => t.url === musicUrl?.replace(/#t=\d+$/, '')) || colaActiva[0] || null

  return (
    <div className={`dashboard-container ${isMinimized ? 'optimized-mode' : ''} ${videoFondoActivo && currentVideoId ? 'video-fondo-activo' : ''}`}>
      {/* Hint de optimizacion */}
      {!isMinimized && (
        <div className="optimization-hint">
          Recomendable minimizar para jugar y reducir consumo de recursos
        </div>
      )}

      {/* Fondo gamer */}
      <div className="gamer-bg" />
      <div className="decoration-orb orb-1" />
      <div className="decoration-orb orb-2" />

      {/* Video fondo */}
      {videoFondoActivo && currentVideoId && (
        <div className="video-fondo-layer">
          <iframe
            src={`https://www.youtube.com/embed/${currentVideoId}?autoplay=1&mute=1&controls=0&showinfo=0&loop=1&playlist=${currentVideoId}`}
            className="video-fondo-iframe"
            allow="autoplay"
            title="Video Fondo"
          />
        </div>
      )}

      {/* Top Bar */}
      <div className="top-bar">
        <div className="drag-region-overlay" />

        <div className="brand-header" style={{ marginBottom: 0, paddingTop: 0 }}>
          <img src={logoIcon} alt="PlayAudio Logo" className="logo-img-icon" style={{ height: 36 }} />
          <div className="brand-text">
            <span className="brand-name" style={{ fontSize: '1.3rem' }}>PlayAudio</span>
            <span className="brand-subtitle">SYSTEM</span>
          </div>
        </div>

        {/* Centro de la top-bar - espacio para arrastrar */}
        <div className="top-bar-center" style={{ flex: 1 }} />

        {/* Estado flotante + ajustes + controles de ventana */}
        <div className="window-controls-area" style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
          <VentanaAjustesFlotante 
            playbackSettings={{
              ...appStatus.playbackSettings,
              autoplay: appStatus.autoplaySugeridas // Usamos la variable de estado principal
            }}
          />
          <VentanaEstadoFlotante
            ip={ip}
            status={status}
            appStatus={appStatus}
            onCargarConfianza={cargarDispositivosConfianza}
            onDesconectar={() => {
              if (window.confirm('Desconectar todos los dispositivos y limpiar cola?')) {
                window.electron.disconnectDevice()
              }
            }}
          />
          <div className="window-controls">
            <div className="control-btn" onClick={() => window.electron.minimizeApp()} title="Minimizar">
              <span>&#9472;</span>
            </div>
            <div className="control-btn close" onClick={() => window.electron.closeApp()} title="Cerrar">
              <span>&#10005;</span>
            </div>
          </div>
        </div>
      </div>

      {/* Area principal: buscador + reproductor oculto */}
      <div className="main-area">
        <div className="seccion-buscador">
          <h2 className="seccion-titulo">BUSCAR EN YOUTUBE</h2>
          <BuscadorYoutube
            onReproducir={reproducirTrack}
            onAgregarCola={agregarACola}
          />
        </div>
      </div>

      {/* Motor de audio oculto */}
      <Reproductor
        url={musicUrl}
        playing={isPlaying}
        volume={volume}
        queue={colaActiva}
        onVideoIdChange={(id) => setCurrentVideoId(id)}
        playbackSettings={{ ...appStatus.playbackSettings, repeatMode: repeticion }}
        suggestedTracks={appStatus.suggestedTracks || []}
        onProgreso={(datos) => setProgreso(datos)}
        seekTiempo={seekTiempo}
      />

      {/* Panel lateral de cola */}
      <PanelCola
        cola={colaActiva}
        sugerencias={appStatus.suggestedTracks || []}
        urlActual={musicUrl}
        visible={colaVisible}
        onCerrar={() => setColaVisible(false)}
        onReproducir={(track) => {
          setMusicUrl(track.url + '#t=' + Date.now())
          setIsPlaying(true)
        }}
        onEliminar={eliminarDeCola}
        onAgregarSugerida={agregarACola}
        autoplaySugeridas={appStatus.autoplaySugeridas ?? true}
        onToggleAutoplay={() => window.electron?.pcToggleAutoplay?.()}
        onRecargarSugeridas={() => window.electron?.pcRecargarSugeridas?.()}
      />

      {/* Barra de reproduccion fija en el footer */}
      <BarraReproduccion
        cancionActual={cancionActual}
        reproduciendo={progreso.isPlaying || isPlaying}
        progreso={progreso.currentTime || 0}
        duracion={progreso.duration || 0}
        repeticion={repeticion}
        volumen={volume}
        onTogglePlay={alternarReproduccion}
        onSiguiente={irASiguiente}
        onAnterior={irAAnterior}
        onCambiarRepeticion={cambiarRepeticion}
        onCambiarVolumen={(v) => setVolume(v)}
        onSeeked={(t) => setSeekTiempo(t)}
        onToggleCola={() => setColaVisible(v => !v)}
        colaAbierta={colaVisible}
        cantidadCola={colaActiva.length}
        videoFondoActivo={videoFondoActivo}
        onToggleVideoFondo={() => setVideoFondoActivo(v => !v)}
      />

      {/* Modal de emparejamiento */}
      {showModal && pairingData && (
        <div className="modal-overlay">
          <div className="modal-content gamer-modal">
            <h3 className="modal-title">SOLICITUD DE CONEXION</h3>
            <p className="modal-text">El dispositivo <strong>{pairingData.deviceName}</strong> intenta conectarse.</p>
            <div className="modal-actions-col">
              <button className="gamer-btn trust" onClick={() => handlePairResponse(true, true)}>CONFIAR SIEMPRE</button>
              <button className="gamer-btn accept" onClick={() => handlePairResponse(true, false)}>CONCEDER UNA VEZ</button>
              <button className="gamer-btn reject" onClick={() => handlePairResponse(false)}>DENEGAR</button>
            </div>
          </div>
        </div>
      )}

      {/* Modal de dispositivos de confianza */}
      {showTrustedModal && (
        <div className="modal-overlay">
          <div className="modal-content gamer-modal trusted-modal">
            <h3 className="modal-title">DISPOSITIVOS DE CONFIANZA</h3>
            {trustedList.length === 0 ? (
              <p className="modal-text">No hay dispositivos guardados.</p>
            ) : (
              <ul className="trusted-list">
                {trustedList.map((device, idx) => (
                  <li key={idx} className="trusted-item">
                    <div className="trusted-info">
                      <span className="trusted-name">{device.name}</span>
                      <span className="trusted-date">
                        {device.date ? new Date(device.date).toLocaleDateString() : ''}
                      </span>
                    </div>
                    <button
                      className="trusted-remove-btn"
                      onClick={() => eliminarDispositivoConfianza(device.name)}
                      title="Eliminar de confianza"
                    >
                      &#10005;
                    </button>
                  </li>
                ))}
              </ul>
            )}
            <div className="modal-actions-col" style={{ marginTop: '15px' }}>
              <button className="gamer-btn reject" onClick={() => setShowTrustedModal(false)}>CERRAR</button>
            </div>
          </div>
        </div>
      )}
    </div>
  )
}

export default App
