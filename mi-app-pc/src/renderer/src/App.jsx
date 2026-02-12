import { useEffect, useState } from 'react'
// import Versions from './components/Versions' // Removed
import Reproductor from './components/Reproductor'
import logoIcon from './assets/logo_icon.png'

function App() {
  const [ip, setIp] = useState('Obteniendo IP...')
  const [status, setStatus] = useState('Esperando conexión...')
  const [musicUrl, setMusicUrl] = useState(null)
  const [isPlaying, setIsPlaying] = useState(false)
  const [volume, setVolume] = useState(50)

  /* Modal State */
  const [showModal, setShowModal] = useState(false)
  const [pairingData, setPairingData] = useState(null)

  /* Modal Dispositivos de Confianza */
  const [showTrustedModal, setShowTrustedModal] = useState(false)
  const [trustedList, setTrustedList] = useState([])

  /* Modo Juego (Optimizacion) */
  const [isMinimized, setIsMinimized] = useState(false)

  /* Estado General App (Clientes, Cola) */
  const [appStatus, setAppStatus] = useState({ connectedClients: 0, queueSize: 0, queue: [], suggestedTracks: [] })

  /* Video Fondo */
  const [videoFondoActivo, setVideoFondoActivo] = useState(false)
  const [currentVideoId, setCurrentVideoId] = useState(null)

  useEffect(() => {
    // Arrays de limpieza
    const cleanups = []

    // Escuchar IP
    if (window.electron && window.electron.onSetIp) {
       cleanups.push(window.electron.onSetIp((newIp) => {
         console.log('IP Recibida:', newIp)
         setIp(newIp)
       }))
    }

    // Escuchar Conexión
    if (window.electron && window.electron.onClientConnected) {
      cleanups.push(window.electron.onClientConnected(() => {
        setStatus('Dispositivo Conectado ✅')
      }))
    }
    
    // Escuchar Petición de Emparejamiento
    if (window.electron && window.electron.onPairRequest) {
      cleanups.push(window.electron.onPairRequest((data) => {
        console.log('Solicitud de emparejamiento:', data)
        setPairingData(data)
        setShowModal(true)
      }))
    }

    // Escuchar Eventos de Música
    if (window.electron) {
      if (window.electron.onMusicPlay) {
        cleanups.push(window.electron.onMusicPlay((url) => {
          console.log('Reproduciendo:', url)
          // Agregar timestamp para forzar re-render en repeat single
          setMusicUrl(String(url).trim() + '#t=' + Date.now())
          setIsPlaying(true)
        }))
      }

      if (window.electron.onMusicPause) {
        cleanups.push(window.electron.onMusicPause(() => {
          console.log('Pausando música')
          setIsPlaying(false)
        }))
      }

      if (window.electron.onSetMusicVolume) {
        cleanups.push(window.electron.onSetMusicVolume((vol) => {
          console.log('Volumen:', vol)
          setVolume(vol)
        }))
      }
    }

    // Escuchar Minimizacion (Modo Juego)
    if (window.electron && window.electron.onAppMinimize) {
      cleanups.push(window.electron.onAppMinimize(() => {
        console.log('App minimizada: Activando Modo Juego')
        setIsMinimized(true)
      }))
    }

    if (window.electron && window.electron.onAppRestore) {
      cleanups.push(window.electron.onAppRestore(() => {
        console.log('App restaurada: Desactivando Modo Juego')
        setIsMinimized(false)
      }))
    }

    // Escuchar Estado App
    if (window.electron && window.electron.onAppStatus) {
      cleanups.push(window.electron.onAppStatus((newStatus) => {
        setAppStatus(newStatus)
      }))
    }

    // Escuchar Music Stop (Limpiar reproductor)
    if (window.electron && window.electron.onMusicStop) {
      cleanups.push(window.electron.onMusicStop(() => {
        setMusicUrl(null)
        setIsPlaying(false)
      }))
    }

    // Cleanup function
    return () => {
      cleanups.forEach(cleanup => cleanup && cleanup())
    }

  }, [])

  const handlePairResponse = (accept, trusted = false) => {
    if (pairingData) {
      window.electron.pairResponse(pairingData.deviceId, accept, trusted)
    }
    setShowModal(false)
    setPairingData(null)
  }

  // Cargar lista de dispositivos de confianza
  const cargarDispositivosConfianza = async () => {
    if (window.electron && window.electron.getTrustedDevices) {
      const lista = await window.electron.getTrustedDevices()
      setTrustedList(lista || [])
      setShowTrustedModal(true)
    }
  }

  // Eliminar un dispositivo de la lista
  const eliminarDispositivoConfianza = async (name) => {
    if (window.electron && window.electron.removeTrustedDevice) {
      const lista = await window.electron.removeTrustedDevice(name)
      setTrustedList(lista || [])
    }
  }

  return (
    <div className={`dashboard-container ${isMinimized ? 'optimized-mode' : ''} ${videoFondoActivo && currentVideoId ? 'video-fondo-activo' : ''}`}>
      {/* Optimization Hint */}
      {!isMinimized && (
        <div className="optimization-hint">
          Recomendable minimizar para jugar y reducir consumo de recursos 🎮
        </div>
      )}
      {/* Background & Effects */}
      <div className="gamer-bg"></div>
      <div className="decoration-orb orb-1"></div>
      <div className="decoration-orb orb-2"></div>

      {/* Video Fondo (capa blur global en toda la pantalla) */}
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

      {/* Top Bar: Logo & Controls */}
      <div className="top-bar">
        <div className="drag-region-overlay"></div>
        
        <div className="brand-header">
           <img src={logoIcon} alt="PlayAudio Logo" className="logo-img-icon" />
           <div className="brand-text">
             <span className="brand-name">PlayAudio</span>
             <span className="brand-subtitle">SYSTEM</span>
           </div>
        </div>

        <div className="window-controls-area">
          <div className="window-controls">
            <div className="control-btn" onClick={() => window.electron.minimizeApp()} title="Minimizar">
              <span>&#9472;</span> {/* Guion bajo */}
            </div>
            <div className="control-btn close" onClick={() => window.electron.closeApp()} title="Cerrar">
              <span>&#10005;</span> {/* X */}
            </div>
          </div>
        </div>
      </div>

      {/* Main Grid Content */}
      <div className="main-content">
        
        {/* Left Column: Status & Info */}
        <div className="info-column">
          <div className="card status-card">
            <h2 className="card-title">ESTADO DEL SISTEMA</h2>
            
            <div className="ip-display">
              <span className="label">IP DEL SERVIDOR</span>
              <div className="value">{ip}</div>
            </div>

            <div className={`connection-status ${status.includes('Conectado') ? 'active' : ''}`}>
              <div className="status-indicator"></div>
              <span>{status}</span>
            </div>
            
            <p className="status-hint">
              {status.includes('Conectado') 
                ? 'Sistema listo para recibir comandos.' 
                : 'Escanea el codigo QR o ingresa la IP en tu movil.'}
            </p>

            <button
              className="download-app-btn"
              onClick={() => window.open('https://drive.google.com/drive/folders/1O7bVjr0EmGZsUKWMAd-sUzAo4E-X0dwL?usp=sharing', '_blank')}
            >
              <span className="download-icon">&#11015;</span>
              DESCARGAR APP MOVIL
            </button>

            <button
              className="trusted-devices-btn"
              onClick={cargarDispositivosConfianza}
            >
              &#9881; DISPOSITIVOS DE CONFIANZA
            </button>
            
            {/* Boton Desconectar Todo */}
            {appStatus.connectedClients > 0 && (
              <button
                className="disconnect-btn"
                style={{ marginTop: '10px', width: '100%', padding: '10px', background: 'rgba(255, 59, 48, 0.1)', color: '#ff3b30', border: '1px solid rgba(255, 59, 48, 0.3)', borderRadius: '8px', cursor: 'pointer', fontWeight: 'bold' }}
                onClick={() => {
                  if(window.confirm('Desconectar todos los dispositivos y limpiar cola?')) {
                    window.electron.disconnectDevice()
                  }
                }}
              >
                DESCONECTAR TODO ({appStatus.connectedClients})
              </button>
            )}
          </div>
        </div>

        {/* Right Column: Player */}
        <div className="player-column">
          <div className="card player-card-container">
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '15px' }}>
              <h2 className="card-title" style={{ margin: 0, borderBottom: 'none', paddingBottom: 0 }}>REPRODUCTOR ACTIVO</h2>
              <button
                onClick={() => setVideoFondoActivo(!videoFondoActivo)}
                style={{
                  padding: '6px 14px',
                  borderRadius: '20px',
                  border: `1px solid ${videoFondoActivo ? 'rgba(0, 198, 255, 0.5)' : 'rgba(255, 255, 255, 0.15)'}`,
                  background: videoFondoActivo ? 'rgba(0, 198, 255, 0.15)' : 'rgba(255, 255, 255, 0.05)',
                  color: videoFondoActivo ? '#00C6FF' : 'rgba(255, 255, 255, 0.5)',
                  cursor: 'pointer',
                  fontSize: '0.7rem',
                  fontFamily: "'Orbitron', sans-serif",
                  letterSpacing: '1px',
                  transition: 'all 0.2s ease'
                }}
              >
                VIDEO FONDO {videoFondoActivo ? 'ON' : 'OFF'}
              </button>
            </div>
            <Reproductor 
              url={musicUrl}
              playing={isPlaying}
              volume={volume}
              queue={appStatus.queue || []}
              onVideoIdChange={(id) => setCurrentVideoId(id)}
              playbackSettings={appStatus.playbackSettings}
              suggestedTracks={appStatus.suggestedTracks || []}
            />
          </div>
        </div>

      </div>

      {/* Versions removed as per user request */}

      {/* Custom Pairing Modal */}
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

      {/* Modal Dispositivos de Confianza */}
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
