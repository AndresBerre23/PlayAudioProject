/* eslint-disable react/prop-types */
import { useEffect, useRef, useState, useCallback } from 'react'
import './Reproductor.css'

function Reproductor({ url, playing, volume }) {
  const playerRef = useRef(null)
  const containerRef = useRef(null)
  const [apiReady, setApiReady] = useState(false)
  const [videoId, setVideoId] = useState(null)
  const progressIntervalRef = useRef(null)

  // Extraer ID del video
  useEffect(() => {
    if (url) {
      // Remover timestamp de repeat single
      const cleanUrl = url.replace(/#t=\d+$/, '')
      const idMatch = cleanUrl.match(
        /(?:youtube\.com\/(?:[^/]+\/.+\/|(?:v|e(?:mbed)?)\/|.*[?&]v=)|youtu\.be\/)([^"&?/\s]{11})/
      )
      const newId = idMatch ? idMatch[1] : null
      if (newId && newId !== videoId) {
        setVideoId(newId)
      } else if (newId && newId === videoId && playerRef.current) {
        // Mismo video (repeat single): reiniciar desde el inicio
        if (playerRef.current.seekTo) {
          playerRef.current.seekTo(0, true)
          playerRef.current.playVideo()
        }
      }
    }
  }, [url])

  // Cargar API de YouTube
  useEffect(() => {
    if (!window.YT) {
      const tag = document.createElement('script')
      tag.src = "https://www.youtube.com/iframe_api"
      const firstScriptTag = document.getElementsByTagName('script')[0]
      firstScriptTag.parentNode.insertBefore(tag, firstScriptTag)
      window.onYouTubeIframeAPIReady = () => setApiReady(true)
    } else {
      setApiReady(true)
    }
  }, [])

  // Enviar progreso al main process cada segundo
  const iniciarPollingProgreso = useCallback(() => {
    if (progressIntervalRef.current) clearInterval(progressIntervalRef.current)
    progressIntervalRef.current = setInterval(() => {
      const player = playerRef.current
      if (player && player.getCurrentTime && player.getDuration) {
        try {
          const currentTime = player.getCurrentTime()
          const duration = player.getDuration()
          const videoData = player.getVideoData ? player.getVideoData() : {}
          const thumbnail = videoId
            ? `https://img.youtube.com/vi/${videoId}/hqdefault.jpg`
            : ''
          if (window.electron && window.electron.sendMusicProgress) {
            window.electron.sendMusicProgress({
              currentTime,
              duration,
              title: videoData.title || '',
              thumbnail
            })
          }
        } catch (e) {
          // Player puede no estar listo
        }
      }
    }, 1000)
  }, [videoId])

  // Detener polling
  const detenerPollingProgreso = useCallback(() => {
    if (progressIntervalRef.current) {
      clearInterval(progressIntervalRef.current)
      progressIntervalRef.current = null
    }
  }, [])

  // Limpiar al desmontar
  useEffect(() => {
    return () => detenerPollingProgreso()
  }, [detenerPollingProgreso])

  // Inicializar / Actualizar Player
  useEffect(() => {
    if (apiReady && videoId && containerRef.current) {
      if (!playerRef.current) {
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
              if (playing) event.target.playVideo()
              event.target.setVolume(volume)
              iniciarPollingProgreso()
            },
            'onStateChange': (event) => {
              // Estado 0 = finalizado
              if (event.data === 0) {
                if (window.electron && window.electron.sendMusicEnded) {
                  window.electron.sendMusicEnded()
                }
              }
              // Estado 1 = reproduciendo
              if (event.data === 1) {
                iniciarPollingProgreso()
              }
              // Estado 2 = pausado
              if (event.data === 2) {
                detenerPollingProgreso()
              }
            }
          }
        })
      } else {
        if (playerRef.current.loadVideoById) {
          playerRef.current.loadVideoById(videoId)
          iniciarPollingProgreso()
        }
      }
    }
  }, [apiReady, videoId])

  // Controlar Play/Pause
  useEffect(() => {
    if (playerRef.current && playerRef.current.playVideo) {
      if (playing) {
        playerRef.current.playVideo()
        iniciarPollingProgreso()
      } else {
        playerRef.current.pauseVideo()
        detenerPollingProgreso()
      }
    }
  }, [playing])

  // Controlar Volumen
  useEffect(() => {
    if (playerRef.current && playerRef.current.setVolume) {
      playerRef.current.setVolume(volume)
    }
  }, [volume])

  // Escuchar comando seek
  useEffect(() => {
    if (window.electron && window.electron.onMusicSeek) {
      const cleanup = window.electron.onMusicSeek((seconds) => {
        if (playerRef.current && playerRef.current.seekTo) {
          playerRef.current.seekTo(seconds, true)
        }
      })
      return cleanup
    }
  }, [])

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
        <div className="track-placeholder">
          <div className="fake-bar"></div>
          <div className="fake-bar short"></div>
        </div>
      </div>
    </div>
  )
}

export default Reproductor
