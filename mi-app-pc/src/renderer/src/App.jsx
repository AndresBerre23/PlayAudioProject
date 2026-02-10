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
          setMusicUrl(String(url).trim())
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

    // Cleanup function
    return () => {
      cleanups.forEach(cleanup => cleanup && cleanup())
    }

  }, [])

  const handlePairResponse = (accept) => {
    if (pairingData) {
      window.electron.pairResponse(pairingData.deviceId, accept)
    }
    setShowModal(false)
    setPairingData(null)
  }

  return (
    <div className="dashboard-container">
      {/* Background & Effects */}
      <div className="gamer-bg"></div>
      <div className="decoration-orb orb-1"></div>
      <div className="decoration-orb orb-2"></div>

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
                : 'Escanea el código QR o ingresa la IP en tu móvil.'}
            </p>
          </div>
        </div>

        {/* Right Column: Player */}
        <div className="player-column">
          <div className="card player-card-container">
            <h2 className="card-title">REPRODUCTOR ACTIVO</h2>
            <Reproductor 
              url={musicUrl}
              playing={isPlaying}
              volume={volume}
            />
          </div>
        </div>

      </div>

  // Versions removed as per user request

      {/* Custom Pairing Modal */}
      {showModal && pairingData && (
        <div className="modal-overlay">
          <div className="modal-content gamer-modal">
            <h3 className="modal-title">¡SOLICITUD DE CONEXIÓN!</h3>
            <p className="modal-text">El dispositivo <strong>{pairingData.deviceName}</strong> intenta conectarse.</p>
            <div className="modal-actions">
              <button className="gamer-btn reject" onClick={() => handlePairResponse(false)}>Denegar</button>
              <button className="gamer-btn accept" onClick={() => handlePairResponse(true)}>CONCEDER ACCESO</button>
            </div>
          </div>
        </div>
      )}
    </div>
  )
}

export default App
