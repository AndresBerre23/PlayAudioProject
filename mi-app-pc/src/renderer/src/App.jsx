import { useEffect, useState } from 'react'
import Versions from './components/Versions'
import Reproductor from './components/Reproductor'

function App() {
  const [ip, setIp] = useState('Obteniendo IP...')
  const [status, setStatus] = useState('Esperando conexión...')
  const [musicUrl, setMusicUrl] = useState(null)
  const [isPlaying, setIsPlaying] = useState(false)
  const [volume, setVolume] = useState(50)

  useEffect(() => {
    // Escuchar IP
    if (window.electron && window.electron.onSetIp) {
       window.electron.onSetIp((newIp) => {
         console.log('IP Recibida:', newIp)
         setIp(newIp)
       })
    }

    // Escuchar Conexión
    if (window.electron && window.electron.onClientConnected) {
      window.electron.onClientConnected(() => {
        setStatus('Dispositivo Conectado ✅')
      })
    }
    
    // Escuchar Petición de Emparejamiento
    if (window.electron && window.electron.onPairRequest) {
      window.electron.onPairRequest((data) => {
        const accept = confirm(`¿Permitir conexión de ${data.deviceName}?`)
        window.electron.pairResponse(data.deviceId, accept)
      })
    }

    // Escuchar Eventos de Música
    if (window.electron) {
      if (window.electron.onMusicPlay) {
        window.electron.onMusicPlay((url) => {
          console.log('Reproduciendo:', url)
          setMusicUrl(String(url).trim())
          setIsPlaying(true)
        })
      }

      if (window.electron.onMusicPause) {
        window.electron.onMusicPause(() => {
          console.log('Pausando música')
          setIsPlaying(false)
        })
      }

      if (window.electron.onSetMusicVolume) {
        window.electron.onSetMusicVolume((vol) => {
          console.log('Volumen:', vol)
          setVolume(vol)
        })
      }
    }

  }, [])

  return (
    <>
      <h1 className="text">Play Audio Project 🎵</h1>
      <p className="tip">IP del Servidor: <code>{ip}</code></p>
      <p className="tip">Estado: <strong>{status}</strong></p>
      
      <div className="actions">
        <div className="action">
          <a href="#" onClick={() => window.electron.minimizeApp()}>Minimizar</a>
        </div>
        <div className="action">
          <a href="#" onClick={() => window.electron.closeApp()}>Cerrar</a>
        </div>
      </div>
      
      <Reproductor 
        url={musicUrl}
        playing={isPlaying}
        volume={volume}
      />

      <Versions />
    </>
  )
}

export default App
