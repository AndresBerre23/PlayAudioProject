/* eslint-disable react/prop-types */
import { useEffect, useRef, useState, useCallback } from 'react'
import './Reproductor.css'

function Reproductor({ url, playing, volume, queue, onVideoIdChange, playbackSettings, suggestedTracks }) {
  const playerRef = useRef(null)
  const containerRef = useRef(null)
  const [apiReady, setApiReady] = useState(false)
  const [videoId, setVideoId] = useState(null)
  const [thumbnail, setThumbnail] = useState(null)
  const progressIntervalRef = useRef(null)
  const mixModeRef = useRef(false)
  const mixDurationRef = useRef(5)

  // Escuchar cambios en playbackSettings
  useEffect(() => {
    if (window.electron && window.electron.onPlaybackSettings) {
      const cleanup = window.electron.onPlaybackSettings((settings) => {
        mixModeRef.current = settings.mixMode || false
        mixDurationRef.current = settings.mixTransitionDuration || 5
      })
      return cleanup
    }
  }, [])

  // Sincronizar mixMode con prop
  useEffect(() => {
    if (playbackSettings) {
      mixModeRef.current = playbackSettings.mixMode || false
      mixDurationRef.current = playbackSettings.mixTransitionDuration || 5
    }
  }, [playbackSettings])

  // Extraer ID del video y tiempo inicial
  useEffect(() => {
    if (url) {
      // Extraer tiempo del URL (#t=segundos)
      const timeMatch = url.match(/#t=(\d+)/)
      const startTime = timeMatch ? parseInt(timeMatch[1], 10) : 0
      
      const cleanUrl = url.replace(/#t=\d+$/, '')
      const idMatch = cleanUrl.match(
        /(?:youtube\.com\/(?:[^/]+\/.+\/|(?:v|e(?:mbed)?)\/|.*[?&]v=)|youtu\.be\/)([^"&?/\s]{11})/
      )
      const newId = idMatch ? idMatch[1] : null
      if (newId && newId !== videoId) {
        setVideoId(newId)
        setThumbnail(`https://img.youtube.com/vi/${newId}/hqdefault.jpg`)
        if (onVideoIdChange) onVideoIdChange(newId)
      } else if (newId && newId === videoId && playerRef.current) {
        // Mismo video: si hay tiempo inicial, hacer seek
        if (startTime > 0 && playerRef.current.seekTo) {
          playerRef.current.seekTo(startTime, true)
        }
        playerRef.current.playVideo()
      }
    } else {
      // Sin URL = limpiar
      setVideoId(null)
      setThumbnail(null)
      if (onVideoIdChange) onVideoIdChange(null)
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

  // Polling de progreso
  const iniciarPollingProgreso = useCallback(() => {
    if (progressIntervalRef.current) clearInterval(progressIntervalRef.current)
    progressIntervalRef.current = setInterval(() => {
      const player = playerRef.current
      if (player && player.getCurrentTime && player.getDuration) {
        try {
          const currentTime = player.getCurrentTime()
          const duration = player.getDuration()
          const videoData = player.getVideoData ? player.getVideoData() : {}
          const thumb = videoId
            ? `https://img.youtube.com/vi/${videoId}/hqdefault.jpg`
            : ''
          if (window.electron && window.electron.sendMusicProgress) {
            window.electron.sendMusicProgress({
              currentTime,
              duration,
              title: videoData.title || '',
              thumbnail: thumb,
              isPlaying: true
            })
          }
        } catch (_e) {
          // Player puede no estar listo
        }
      }
    }, 1000)
  }, [videoId])

  const detenerPollingProgreso = useCallback(() => {
    if (progressIntervalRef.current) {
      clearInterval(progressIntervalRef.current)
      progressIntervalRef.current = null
    }
  }, [])

  useEffect(() => {
    return () => detenerPollingProgreso()
  }, [detenerPollingProgreso])

  // Inicializar / Actualizar Player (iframe oculto)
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
            'controls': 0,
            'showinfo': 0,
            'origin': window.location.origin
          },
          events: {
            'onReady': (event) => {
              if (playing) event.target.playVideo()
              event.target.setVolume(volume)
              iniciarPollingProgreso()
            },
            'onStateChange': (event) => {
              if (event.data === 0) {
                // La canción terminó
                if (mixModeRef.current && playerRef.current) {
                  // Modo Mix activo: hacer crossfade gradual
                  const player = playerRef.current
                  const currentVol = player.getVolume()
                  const duration = mixDurationRef.current * 1000 // convertir a ms
                  const steps = 20
                  const stepTime = duration / steps
                  const volStep = currentVol / steps
                  let currentStep = 0
                  
                  const fadeOut = setInterval(() => {
                    currentStep++
                    if (currentStep >= steps) {
                      clearInterval(fadeOut)
                      // Volumen llegó a 0, enviar evento de fin
                      if (window.electron && window.electron.sendMusicEnded) {
                        window.electron.sendMusicEnded()
                      }
                    } else {
                      player.setVolume(currentVol - (volStep * currentStep))
                    }
                  }, stepTime)
                } else {
                  // Modo normal: terminar inmediatamente
                  if (window.electron && window.electron.sendMusicEnded) {
                    window.electron.sendMusicEnded()
                  }
                }
              }
              if (event.data === 1) {
                iniciarPollingProgreso()
                // Detectar video no reproducible (duracion 0 despues de 5s)
                setTimeout(() => {
                  const player = playerRef.current
                  if (player && player.getDuration && player.getDuration() <= 0) {
                    if (window.electron && window.electron.sendMusicError) {
                      window.electron.sendMusicError(videoId)
                    }
                  }
                }, 5000)
              }
              if (event.data === 2) {
                // Enviar estado pausado al movil antes de detener polling
                const player = playerRef.current
                if (player && player.getCurrentTime && player.getDuration && window.electron && window.electron.sendMusicProgress) {
                  const videoData = player.getVideoData ? player.getVideoData() : {}
                  const thumb = videoId ? `https://img.youtube.com/vi/${videoId}/hqdefault.jpg` : ''
                  window.electron.sendMusicProgress({
                    currentTime: player.getCurrentTime(),
                    duration: player.getDuration(),
                    title: videoData.title || '',
                    thumbnail: thumb,
                    isPlaying: false
                  })
                }
                detenerPollingProgreso()
              }
            },
            // Detectar videos con embed restringido (101/150) o eliminados (100)
            'onError': (event) => {
              const errorCode = event.data
              if (errorCode === 100 || errorCode === 101 || errorCode === 150) {
                detenerPollingProgreso()
                if (window.electron && window.electron.sendMusicError) {
                  window.electron.sendMusicError(videoId)
                }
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
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [apiReady, videoId])

  // Play/Pause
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
  }, [playing, iniciarPollingProgreso, detenerPollingProgreso])

  // Volumen
  useEffect(() => {
    if (playerRef.current && playerRef.current.setVolume) {
      playerRef.current.setVolume(volume)
    }
  }, [volume])

  // Seek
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

  // Responder a solicitudes de estado actual desde el movil
  useEffect(() => {
    if (window.electron && window.electron.onRequestProgress) {
      const cleanup = window.electron.onRequestProgress(() => {
        const player = playerRef.current
        if (player && player.getCurrentTime && player.getDuration && window.electron.sendMusicProgress) {
          try {
            const currentTime = player.getCurrentTime()
            const duration = player.getDuration()
            const videoData = player.getVideoData ? player.getVideoData() : {}
            const thumb = videoId ? `https://img.youtube.com/vi/${videoId}/hqdefault.jpg` : ''
            const playerState = player.getPlayerState ? player.getPlayerState() : -1
            window.electron.sendMusicProgress({
              currentTime,
              duration,
              title: videoData.title || '',
              thumbnail: thumb,
              isPlaying: playerState === 1
            })
          } catch (_) {}
        }
      })
      return cleanup
    }
  }, [videoId])

  // Titulo actual de la cola
  const cancionActual = queue && queue.length > 0
    ? queue.find((t) => t.url === url?.replace(/#t=\d+$/, '')) || queue[0]
    : null

  return (
    <div className="reproductor-redesign">
      {/* Iframe oculto (solo audio) */}
      <div className="yt-iframe-hidden">
        <div ref={containerRef} id="youtube-player"></div>
      </div>

      {/* Portada */}
      <div className="portada-section">
        {thumbnail ? (
          <img
            src={thumbnail}
            alt="Portada"
            className="portada-img"
          />
        ) : (
          <div className="portada-placeholder">
            <span className="portada-icon">&#9835;</span>
            <span className="portada-text">SIN REPRODUCCION</span>
          </div>
        )}
        {/* Indicador de estado */}
        <div className="portada-status">
          <span className={`portada-dot ${playing ? 'active' : ''}`}></span>
          <span className="portada-status-text">
            {playing ? 'REPRODUCIENDO' : (thumbnail ? 'PAUSADO' : 'ESPERANDO')}
          </span>
        </div>
        {cancionActual && (
          <div className="portada-track-info">
            <span className="portada-track-title">{cancionActual.title}</span>
            <span className="portada-track-author">{cancionActual.author}</span>
          </div>
        )}
        
        {/* Panel de Ajustes (Repeat/Autoplay) */}
        {playbackSettings && (
           <div className="portada-settings">
              {/* Autoplay */}
              <div className={`setting-badge ${playbackSettings.autoplay ? 'active' : ''}`} title="Autoplay Sugeridas">
                 <span className="setting-icon">&#9658;|</span> {/* Icono Skip/Play */}
                 <span className="setting-label">AUTO</span>
              </div>
              
              {/* Repeat */}
              <div className={`setting-badge ${playbackSettings.repeatMode !== 'off' ? 'active' : ''}`} title={`Repetir: ${playbackSettings.repeatMode}`}>
                 <span className="setting-icon">&#10227;</span> {/* Icono Loop */}
                 {playbackSettings.repeatMode === 'single' && <span className="setting-sub">1</span>}
              </div>
           </div>
        )}
      </div>

      {/* Listas (Cola y Sugerencias) */}
      <div className="listas-container">
        
        {/* Cola de Reproduccion */}
        <div className="cola-section">
          <h3 className="cola-title">COLA DE REPRODUCCION ({queue ? queue.length : 0})</h3>
          {queue && queue.length > 0 ? (
            <div className="cola-list">
              {queue.map((track, index) => (
                <div
                  key={index}
                  className={`cola-item ${track.url === url?.replace(/#t=\d+$/, '') ? 'cola-item-active' : ''}`}
                >
                  <img
                    src={track.thumbnailUrl || `https://img.youtube.com/vi/${track.videoId}/default.jpg`}
                    alt=""
                    className="cola-item-thumb"
                  />
                  <div className="cola-item-info">
                    <span className="cola-item-title">{track.title}</span>
                    <span className="cola-item-author">{track.author}</span>
                  </div>
                  <span className="cola-item-index">{index + 1}</span>
                </div>
              ))}
            </div>
          ) : (
            <div className="cola-empty">Cola vacia</div>
          )}
        </div>

        {/* Sugerencias (Visible solo si hay items) */}
        {suggestedTracks && suggestedTracks.length > 0 && (
          <div className="cola-section sugerencias-section">
            <h3 className="cola-title sugerencias-title">
              <span style={{ color: '#00C6FF' }}>✦</span> SUGERENCIAS ({suggestedTracks.length})
            </h3>
            <div className="cola-list sugerencias-list">
              {suggestedTracks.map((track, index) => (
                <div key={`sug-${index}`} className="cola-item sugerencia-item">
                  <img
                    src={track.thumbnailUrl || `https://img.youtube.com/vi/${track.videoId}/default.jpg`}
                    alt=""
                    className="cola-item-thumb"
                  />
                  <div className="cola-item-info">
                    <span className="cola-item-title">{track.title}</span>
                    <span className="cola-item-author">{track.author}</span>
                  </div>
                  <button className="add-btn" title="Autoplay usará esto si cola termina">+</button>
                </div>
              ))}
            </div>
          </div>
        )}

      </div>
    </div>
  )
}

export default Reproductor
