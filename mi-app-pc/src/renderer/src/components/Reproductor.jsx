/* eslint-disable react/prop-types */
import { useEffect, useRef, useState } from 'react'
import './Reproductor.css'

function Reproductor({ url, playing, volume }) {
  const playerRef = useRef(null)
  const containerRef = useRef(null)
  const [apiReady, setApiReady] = useState(false)
  const [videoId, setVideoId] = useState(null)

  // 1. Extraer ID del video
  useEffect(() => {
    if (url) {
      const idMatch = url.match(/(?:youtube\.com\/(?:[^\/]+\/.+\/|(?:v|e(?:mbed)?)\/|.*[?&]v=)|youtu\.be\/)([^"&?\/\s]{11})/)
      const newId = idMatch ? idMatch[1] : null
      if (newId && newId !== videoId) {
        console.log('Nuevo Video ID:', newId)
        setVideoId(newId)
      }
    }
  }, [url])

  // 2. Cargar API de YouTube
  useEffect(() => {
    if (!window.YT) {
      const tag = document.createElement('script')
      tag.src = "https://www.youtube.com/iframe_api"
      const firstScriptTag = document.getElementsByTagName('script')[0]
      firstScriptTag.parentNode.insertBefore(tag, firstScriptTag)
      
      window.onYouTubeIframeAPIReady = () => {
        setApiReady(true)
      }
    } else {
      setApiReady(true)
    }
  }, [])

  // 3. Inicializar / Actualizar Player
  useEffect(() => {
    if (apiReady && videoId && containerRef.current) {
      if (!playerRef.current) {
        // Crear Player
        playerRef.current = new window.YT.Player(containerRef.current, {
          height: '100%',
          width: '100%',
          videoId: videoId,
          playerVars: {
            'playsinline': 1,
            'autoplay': 1,
            'controls': 1,
            'showinfo': 1,
            'origin': window.location.origin
          },
          events: {
            'onReady': (event) => {
              // Sincronizar estado inicial
              if (playing) event.target.playVideo()
              event.target.setVolume(volume)
            }
          }
        })
      } else {
        // Cargar nuevo video
        // playerRef.current.loadVideoById(videoId) // A veces falla si no está listo
         if (playerRef.current.loadVideoById) {
             playerRef.current.loadVideoById(videoId)
         }
      }
    }
  }, [apiReady, videoId])

  // 4. Controlar Play/Pause/Volumen
  useEffect(() => {
    if (playerRef.current && playerRef.current.playVideo) {
      if (playing) {
        playerRef.current.playVideo()
      } else {
        playerRef.current.pauseVideo()
      }
    }
  }, [playing])

  useEffect(() => {
    if (playerRef.current && playerRef.current.setVolume) {
      playerRef.current.setVolume(volume)
    }
  }, [volume])

  return (
    <div className="player-card">
      <div className="player-wrapper">
        <div ref={containerRef} id="youtube-player"></div>
      </div>
      
      <div className="now-playing-info">
        <div className="status-indicator">
          <span className={`status-dot ${playing ? 'active' : ''}`}></span>
          <span className="status-text">{playing ? 'REPRODUCIENDO' : 'PAUSADO'}</span>
        </div>
        
        {/* Aquí podríamos poner el título si la API de YouTube lo devolviera fácil, 
            por ahora mantenemos el estilo visual */}
        <div className="track-placeholder">
          <div className="fake-bar"></div>
          <div className="fake-bar short"></div>
        </div>
      </div>
    </div>
  )
}

export default Reproductor
