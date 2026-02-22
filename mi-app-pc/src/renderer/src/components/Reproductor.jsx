/* eslint-disable react/prop-types */
import { useEffect, useRef, useState, useCallback } from 'react'
import './Reproductor.css'

/*
 * Reproductor con crossfade real usando dos players de YouTube simultáneos.
 * Toda la lógica de control usa REFS para evitar race conditions con el estado de React.
 */
function Reproductor({ url, playing, volume, queue, onVideoIdChange, playbackSettings, suggestedTracks }) {
  const containerARef = useRef(null) // contenedor permanente del player A
  const containerBRef = useRef(null) // contenedor permanente del player B

  // Estado solo para la UI (portada, miniatura)
  const [apiReady, setApiReady] = useState(false)
  const [thumbnail, setThumbnail] = useState(null)
  const [videoIdUI, setVideoIdUI] = useState(null)

  // Refs del estado interno (no disparan re-renders)
  const playerARef = useRef(null)        // player permanente A
  const playerBRef = useRef(null)        // player permanente B
  const playerActivoEsARef = useRef(true) // indica si A es el activo
  const videoIdActualRef = useRef(null)
  const mixModeRef = useRef(false)
  const mixDurationRef = useRef(5)
  const volumenBaseRef = useRef(100)
  const crossfadeActivoRef = useRef(false)
  const crossfadeTimerRef = useRef(null)
  const progressTimerRef = useRef(null)
  const apiReadyRef = useRef(false)
  const autoCrossfadeIniciadoRef = useRef(false) // evitar doble disparo
  const esAutoCrossfadeRef = useRef(false) // indica si el crossfade fue auto-iniciado
  const skipSilenceRef = useRef(false)
  const inicioSaltadoRef = useRef(false) // para saber si ya se salto el inicio

  // Sincronizar playbackSettings inicial
  useEffect(() => {
    if (playbackSettings) {
      mixModeRef.current = playbackSettings.mixMode || false
      mixDurationRef.current = playbackSettings.mixTransitionDuration || 5
      skipSilenceRef.current = playbackSettings.skipSilence || false
    }
  }, [playbackSettings])

  // Getters del player activo/inactivo
  const getPlayerActivo = () => playerActivoEsARef.current ? playerARef.current : playerBRef.current
  const getPlayerInactivo = () => playerActivoEsARef.current ? playerBRef.current : playerARef.current
  const getContainerActivo = () => playerActivoEsARef.current ? containerARef.current : containerBRef.current
  const getContainerInactivo = () => playerActivoEsARef.current ? containerBRef.current : containerARef.current

  // Extraer videoId de una URL de YouTube
  const extraerVideoId = (urlParam) => {
    if (!urlParam) return null
    const clean = urlParam.replace(/#t=\d+$/, '')
    const m = clean.match(/(?:youtube\.com\/(?:[^/]+\/.+\/|(?:v|e(?:mbed)?)\/|.*[?&]v=)|youtu\.be\/)([^"&?/\s]{11})/)
    return m ? m[1] : null
  }

  // Sincronizar ajustes de mixMode desde el main process
  useEffect(() => {
    if (window.electron && window.electron.onPlaybackSettings) {
      const cleanup = window.electron.onPlaybackSettings((settings) => {
        mixModeRef.current = settings.mixMode || false
        mixDurationRef.current = settings.mixTransitionDuration || 5
        skipSilenceRef.current = settings.skipSilence || false
      })
      return cleanup
    }
  }, [])

  // Sincronizar ajustes desde la prop (segunda fuente de verdad)
  useEffect(() => {
    if (playbackSettings) {
      mixModeRef.current = playbackSettings.mixMode || false
      mixDurationRef.current = playbackSettings.mixTransitionDuration || 5
    }
  }, [playbackSettings])

  // Detener polling de progreso
  const detenerPolling = useCallback(() => {
    if (progressTimerRef.current) {
      clearInterval(progressTimerRef.current)
      progressTimerRef.current = null
    }
  }, [])

  // Obtener siguiente cancion de la cola
  const obtenerSiguienteEnCola = useCallback(() => {
    if (!queue || queue.length === 0) return null
    const urlActual = url?.replace(/#t=\d+$/, '') || ''
    const idx = queue.findIndex(t => t.url === urlActual)
    if (idx >= 0 && idx < queue.length - 1) return queue[idx + 1]
    return null
  }, [queue, url])

  // Iniciar polling de progreso usando el player activo
  const iniciarPolling = useCallback(() => {
    detenerPolling()
    progressTimerRef.current = setInterval(() => {
      const p = getPlayerActivo()
      if (p && p.getCurrentTime && p.getDuration) {
        try {
          const currentTime = p.getCurrentTime()
          const duration = p.getDuration()
          const videoData = p.getVideoData ? p.getVideoData() : {}
          const vid = videoIdActualRef.current
          if (window.electron && window.electron.sendMusicProgress) {
            window.electron.sendMusicProgress({
              currentTime,
              duration,
              title: videoData.title || '',
              thumbnail: vid ? `https://img.youtube.com/vi/${vid}/hqdefault.jpg` : '',
              isPlaying: true
            })
          }

          // Auto-crossfade: detectar que la cancion esta por terminar
          if (mixModeRef.current && !crossfadeActivoRef.current && !autoCrossfadeIniciadoRef.current && duration > 0) {
            const tiempoRestante = duration - currentTime
            const duracionCrossfade = mixDurationRef.current || 5
            if (tiempoRestante <= duracionCrossfade && tiempoRestante > 0) {
              const siguiente = obtenerSiguienteEnCola()
              if (siguiente) {
                const sigId = extraerVideoId(siguiente.url)
                if (sigId) {
                  autoCrossfadeIniciadoRef.current = true
                  // Enviar MUSIC_ENDED al movil para que maneje las sugeridas
                  if (window.electron && window.electron.sendMusicEnded) {
                    window.electron.sendMusicEnded()
                  }
                  iniciarCrossfadeHaciaAuto(sigId)
                }
              }
            }
          }
          
          // Skip Silence: terminar antes del silencio final
          if (skipSilenceRef.current && !crossfadeActivoRef.current && duration > 0) {
            const tiempoRestante = duration - currentTime
            // Terminar 10 segundos antes del final (silencio/outro)
            if (tiempoRestante <= 10 && tiempoRestante > 0) {
              if (window.electron && window.electron.sendMusicEnded) {
                window.electron.sendMusicEnded()
              }
            }
          }
        } catch (_) {}
      }
    }, 1000)
  }, [detenerPolling, obtenerSiguienteEnCola])

  // Cancelar crossfade en curso sin destruir players
  const cancelarCrossfade = useCallback(() => {
    if (crossfadeTimerRef.current) {
      clearInterval(crossfadeTimerRef.current)
      crossfadeTimerRef.current = null
    }
    crossfadeActivoRef.current = false
  }, [])

  // Crear un nuevo player de YouTube en un contenedor dado
  const crearYTPlayer = useCallback((containerEl, videoIdParam, volInicial, onReady, onStateChange, onError) => {
    if (!window.YT || !window.YT.Player) return null
    const div = document.createElement('div')
    containerEl.innerHTML = ''
    containerEl.appendChild(div)
    return new window.YT.Player(div, {
      height: '100%',
      width: '100%',
      videoId: videoIdParam,
      playerVars: {
        playsinline: 1,
        autoplay: 1,
        controls: 0,
        showinfo: 0,
        origin: window.location.origin
      },
      events: {
        onReady: (e) => {
          e.target.setVolume(volInicial)
          e.target.playVideo()
          if (onReady) onReady(e)
        },
        onStateChange: (e) => { if (onStateChange) onStateChange(e) },
        onError: (e) => { if (onError) onError(e) }
      }
    })
  }, [])

  // Finalizar crossfade: el player inactivo (entrante) pasa a ser el activo
  const finalizarCrossfade = useCallback((volObjetivo) => {
    // Silenciar el player que estaba activo (ahora inactivo)
    const pViejo = getPlayerActivo()
    try { if (pViejo) pViejo.setVolume(0) } catch (_) {}
    try { if (pViejo) pViejo.pauseVideo() } catch (_) {}

    // Intercambiar: el inactivo es ahora el activo
    playerActivoEsARef.current = !playerActivoEsARef.current

    // Asegurar volumen correcto en el nuevo activo
    const pNuevo = getPlayerActivo()
    try { if (pNuevo) pNuevo.setVolume(volObjetivo) } catch (_) {}

    crossfadeActivoRef.current = false
    crossfadeTimerRef.current = null

    // Si fue auto-crossfade, notificar al main para que avance la cola
    if (esAutoCrossfadeRef.current) {
      esAutoCrossfadeRef.current = false
      if (window.electron && window.electron.sendMusicEnded) {
        window.electron.sendMusicEnded()
      }
    }

    iniciarPolling()
  }, [iniciarPolling])

  // Ejecutar crossfade animando volumen entre los dos players permanentes
  const ejecutarCrossfade = useCallback((volObjetivo, duracionMs) => {
    cancelarCrossfade()
    crossfadeActivoRef.current = true

    const pasos = 50
    const msPorPaso = Math.max(40, duracionMs / pasos)
    let paso = 0

    // Volumen inicial: activo al maximo, inactivo en 0
    const pActivo = getPlayerActivo()
    const pInactivo = getPlayerInactivo()
    try { if (pActivo) pActivo.setVolume(volObjetivo) } catch (_) {}
    try { if (pInactivo) pInactivo.setVolume(0) } catch (_) {}

    crossfadeTimerRef.current = setInterval(() => {
      paso++
      const t = paso / pasos
      const volActivo = Math.max(0, Math.round(volObjetivo * (1 - t)))
      const volEntrante = Math.min(volObjetivo, Math.round(volObjetivo * t))

      // Los refs pueden cambiar si se interrumpe, capturar del estado actual
      const pA = getPlayerActivo()
      const pI = getPlayerInactivo()
      try { if (pA) pA.setVolume(volActivo) } catch (_) {}
      try { if (pI) pI.setVolume(volEntrante) } catch (_) {}

      if (paso >= pasos) {
        clearInterval(crossfadeTimerRef.current)
        finalizarCrossfade(volObjetivo)
      }
    }, msPorPaso)
  }, [cancelarCrossfade, finalizarCrossfade])

  // Callbacks de eventos para ambos players (reaccionan al player activo)
  const hacerCallbacksPlayer = useCallback(() => ({
    onReady: (e) => {
      volumenBaseRef.current = e.target.getVolume() || volumenBaseRef.current
      
      // Skip Silence: saltar el inicio de la canción
      if (skipSilenceRef.current && !inicioSaltadoRef.current) {
        inicioSaltadoRef.current = true
        // Saltar a 10 segundos (típicamente después de intro/silencio)
        setTimeout(() => {
          try {
            e.target.seekTo(10, true)
            e.target.playVideo()
          } catch (_) {}
        }, 500)
      }
      
      iniciarPolling()
    },
    onStateChange: (e) => {
      // Cuando la canción termina (estado 0)
      if (e.data === 0 && !crossfadeActivoRef.current) {
        if (window.electron && window.electron.sendMusicEnded) window.electron.sendMusicEnded()
      }
      // Cuando empieza a reproducir (estado 1)
      if (e.data === 1) {
        iniciarPolling()
        
        // Reiniciar flag de inicio saltado cuando cambia de canción
        if (skipSilenceRef.current) {
          inicioSaltadoRef.current = false
        }
        
        setTimeout(() => {
          const p = getPlayerActivo()
          if (p && p.getDuration && p.getDuration() <= 0) {
            if (window.electron && window.electron.sendMusicError) {
              window.electron.sendMusicError(videoIdActualRef.current)
            }
          }
        }, 5000)
      }
      // Cuando se pausa (estado 2)
      if (e.data === 2) {
        detenerPolling()
        const p = getPlayerActivo()
        if (p && p.getCurrentTime && window.electron && window.electron.sendMusicProgress) {
          try {
            const vd = p.getVideoData ? p.getVideoData() : {}
            const vid = videoIdActualRef.current
            window.electron.sendMusicProgress({
              currentTime: p.getCurrentTime(),
              duration: p.getDuration ? p.getDuration() : 0,
              title: vd.title || '',
              thumbnail: vid ? `https://img.youtube.com/vi/${vid}/hqdefault.jpg` : '',
              isPlaying: false
            })
          } catch (_) {}
        }
      }
    },
    onError: (e) => {
      const code = e.data
      if (code === 100 || code === 101 || code === 150) {
        detenerPolling()
        if (window.electron && window.electron.sendMusicError) {
          window.electron.sendMusicError(videoIdActualRef.current)
        }
      }
    }
  }), [iniciarPolling, detenerPolling])

  // Cambio directo de video sin crossfade (no Mix DJ)
  const cambiarVideoDirecto = useCallback((newId) => {
    cancelarCrossfade()
    autoCrossfadeIniciadoRef.current = false
    videoIdActualRef.current = newId
    setVideoIdUI(newId)
    setThumbnail(`https://img.youtube.com/vi/${newId}/hqdefault.jpg`)
    if (onVideoIdChange) onVideoIdChange(newId)

    const pActivo = getPlayerActivo()
    if (pActivo && pActivo.loadVideoById) {
      try {
        pActivo.setVolume(volumenBaseRef.current)
        pActivo.loadVideoById(newId)
        iniciarPolling()
      } catch (_) {}
    } else {
      // No hay player activo: crear en el container A
      const container = getContainerActivo()
      if (container) {
        const cbs = hacerCallbacksPlayer()
        const vol = volumenBaseRef.current || 100
        playerARef.current = crearYTPlayer(container, newId, vol, cbs.onReady, cbs.onStateChange, cbs.onError)
        playerActivoEsARef.current = true
      }
    }
  }, [cancelarCrossfade, onVideoIdChange, iniciarPolling, hacerCallbacksPlayer, crearYTPlayer])

  // Iniciar crossfade: cargar nuevo video en el player INACTIVO y luego animar volumen
  const iniciarCrossfadeHacia = useCallback((newId) => {
    cancelarCrossfade()
    autoCrossfadeIniciadoRef.current = false

    const volObjetivo = volumenBaseRef.current || volume || 100

    setThumbnail(`https://img.youtube.com/vi/${newId}/hqdefault.jpg`)
    if (onVideoIdChange) onVideoIdChange(newId)
    videoIdActualRef.current = newId
    setVideoIdUI(newId)

    const containerInactivo = getContainerInactivo()
    const pInactivo = getPlayerInactivo()

    if (!containerInactivo) {
      cambiarVideoDirecto(newId)
      return
    }

    // Si el player inactivo ya existe, solo cargar nuevo video
    // Si no existe, crearlo en el container inactivo
    if (pInactivo && pInactivo.loadVideoById) {
      try {
        pInactivo.setVolume(0)
        pInactivo.loadVideoById(newId)
        // Esperar a que empiece a reproducir para iniciar el crossfade
        const checkReady = setInterval(() => {
          const est = pInactivo.getPlayerState ? pInactivo.getPlayerState() : -1
          if (est === 1) { // reproduciendo
            clearInterval(checkReady)
            ejecutarCrossfade(volObjetivo, mixDurationRef.current * 1000)
          }
        }, 200)
        // Timeout de seguridad: si tarda mas de 5s, iniciar de todas formas
        setTimeout(() => clearInterval(checkReady), 5000)
      } catch (_) {
        cambiarVideoDirecto(newId)
      }
    } else {
      // Player inactivo no existe aun: crearlo
      const cbs = hacerCallbacksPlayer()
      const nuevoPlayer = crearYTPlayer(
        containerInactivo,
        newId,
        0,
        // onReady: jugador inactivo listo, iniciar crossfade
        () => {
          if (playerActivoEsARef.current) {
            playerBRef.current = nuevoPlayer
          } else {
            playerARef.current = nuevoPlayer
          }
          ejecutarCrossfade(volObjetivo, mixDurationRef.current * 1000)
        },
        cbs.onStateChange,
        () => cambiarVideoDirecto(newId) // error: cambio directo
      )
      if (playerActivoEsARef.current) {
        playerBRef.current = nuevoPlayer
      } else {
        playerARef.current = nuevoPlayer
      }
    }
  }, [
    cancelarCrossfade,
    crearYTPlayer,
    ejecutarCrossfade,
    cambiarVideoDirecto,
    hacerCallbacksPlayer,
    onVideoIdChange,
    volume
  ])

  // Crossfade automatico al final de la cancion (disparado desde el polling)
  const iniciarCrossfadeHaciaAuto = useCallback((newId) => {
    cancelarCrossfade()
    esAutoCrossfadeRef.current = true

    const volObjetivo = volumenBaseRef.current || volume || 100

    setThumbnail(`https://img.youtube.com/vi/${newId}/hqdefault.jpg`)
    if (onVideoIdChange) onVideoIdChange(newId)
    videoIdActualRef.current = newId
    setVideoIdUI(newId)

    const containerInactivo = getContainerInactivo()
    const pInactivo = getPlayerInactivo()

    if (!containerInactivo) {
      cambiarVideoDirecto(newId)
      return
    }

    if (pInactivo && pInactivo.loadVideoById) {
      try {
        pInactivo.setVolume(0)
        pInactivo.loadVideoById(newId)
        const checkReady = setInterval(() => {
          const est = pInactivo.getPlayerState ? pInactivo.getPlayerState() : -1
          if (est === 1) {
            clearInterval(checkReady)
            ejecutarCrossfade(volObjetivo, mixDurationRef.current * 1000)
          }
        }, 200)
        setTimeout(() => clearInterval(checkReady), 5000)
      } catch (_) {
        cambiarVideoDirecto(newId)
      }
    } else {
      const cbs = hacerCallbacksPlayer()
      const nuevoPlayer = crearYTPlayer(
        containerInactivo,
        newId,
        0,
        () => {
          if (playerActivoEsARef.current) {
            playerBRef.current = nuevoPlayer
          } else {
            playerARef.current = nuevoPlayer
          }
          ejecutarCrossfade(volObjetivo, mixDurationRef.current * 1000)
        },
        cbs.onStateChange,
        () => cambiarVideoDirecto(newId)
      )
      if (playerActivoEsARef.current) {
        playerBRef.current = nuevoPlayer
      } else {
        playerARef.current = nuevoPlayer
      }
    }
  }, [
    cancelarCrossfade,
    crearYTPlayer,
    ejecutarCrossfade,
    cambiarVideoDirecto,
    hacerCallbacksPlayer,
    onVideoIdChange,
    volume
  ])

  // Handler principal: detectar cambio de URL
  useEffect(() => {
    if (!apiReadyRef.current) return

    // Sincronizar mixMode desde props (evita race condition con el useEffect de playbackSettings)
    if (playbackSettings) {
      mixModeRef.current = playbackSettings.mixMode || false
      mixDurationRef.current = playbackSettings.mixTransitionDuration || 5
    }

    const newId = extraerVideoId(url)

    if (!newId) {
      videoIdActualRef.current = null
      setVideoIdUI(null)
      setThumbnail(null)
      if (onVideoIdChange) onVideoIdChange(null)
      return
    }

    // Mismo video: solo seek o play
    if (newId === videoIdActualRef.current) {
      // Si hay crossfade activo, no interrumpir con seek
      if (crossfadeActivoRef.current) return
      const timeMatch = url?.match(/#t=(\d+)/)
      const startTime = timeMatch ? parseInt(timeMatch[1], 10) : 0
      const pActivo = getPlayerActivo()
      if (startTime > 0 && pActivo && pActivo.seekTo) {
        pActivo.seekTo(startTime, true)
      } else if (pActivo && pActivo.playVideo) {
        pActivo.playVideo()
      }
      return
    }

    // Nuevo video: elegir entre crossfade o cambio directo
    const pActivo = getPlayerActivo()
    const puedeHacerCrossfade = !!(pActivo)

    if (mixModeRef.current && puedeHacerCrossfade) {
      iniciarCrossfadeHacia(newId)
    } else {
      cambiarVideoDirecto(newId)
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [url, apiReady])

  // Cargar API de YouTube
  useEffect(() => {
    const inicializar = () => {
      apiReadyRef.current = true
      setApiReady(true)

      // Si ya habia una URL pendiente, procesarla ahora
      const pendienteId = extraerVideoId(url)
      if (pendienteId && !getPlayerActivo() && containerARef.current) {
        videoIdActualRef.current = pendienteId
        setVideoIdUI(pendienteId)
        setThumbnail(`https://img.youtube.com/vi/${pendienteId}/hqdefault.jpg`)
        if (onVideoIdChange) onVideoIdChange(pendienteId)

        playerARef.current = crearYTPlayer(
          containerARef.current,
          pendienteId,
          volume,
          (e) => {
            volumenBaseRef.current = volume
            if (playing) e.target.playVideo()
            iniciarPolling()
          },
          (e) => {
            if (e.data === 0 && !crossfadeActivoRef.current) {
              if (window.electron && window.electron.sendMusicEnded) {
                window.electron.sendMusicEnded()
              }
            }
            if (e.data === 1) {
              iniciarPolling()
              setTimeout(() => {
                const p = getPlayerActivo()
                if (p && p.getDuration && p.getDuration() <= 0) {
                  if (window.electron && window.electron.sendMusicError) {
                    window.electron.sendMusicError(videoIdActualRef.current)
                  }
                }
              }, 5000)
            }
            if (e.data === 2) {
              detenerPolling()
              const p = getPlayerActivo()
              if (p && p.getCurrentTime && window.electron && window.electron.sendMusicProgress) {
                const vd = p.getVideoData ? p.getVideoData() : {}
                const vid = videoIdActualRef.current
                window.electron.sendMusicProgress({
                  currentTime: p.getCurrentTime(),
                  duration: p.getDuration ? p.getDuration() : 0,
                  title: vd.title || '',
                  thumbnail: vid ? `https://img.youtube.com/vi/${vid}/hqdefault.jpg` : '',
                  isPlaying: false
                })
              }
            }
          },
          (e) => {
            const code = e.data
            if (code === 100 || code === 101 || code === 150) {
              detenerPolling()
              if (window.electron && window.electron.sendMusicError) {
                window.electron.sendMusicError(videoIdActualRef.current)
              }
            }
          }
        )
        playerActivoEsARef.current = true
      }
    }

    if (window.YT && window.YT.Player) {
      inicializar()
    } else {
      const tag = document.createElement('script')
      tag.src = 'https://www.youtube.com/iframe_api'
      const first = document.getElementsByTagName('script')[0]
      first.parentNode.insertBefore(tag, first)
      window.onYouTubeIframeAPIReady = inicializar
    }

    return () => {
      detenerPolling()
      cancelarCrossfade()
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])

  // Play/Pause: actuar sobre el player activo actual
  useEffect(() => {
    const p = getPlayerActivo()
    if (!p || !p.playVideo) return
    // No interrumpir durante crossfade
    if (crossfadeActivoRef.current) return
    if (playing) {
      p.playVideo()
      iniciarPolling()
    } else {
      p.pauseVideo()
      detenerPolling()
    }
  }, [playing, iniciarPolling, detenerPolling])

  // Volumen (no cambiar durante crossfade activo)
  useEffect(() => {
    if (!crossfadeActivoRef.current) {
      const p = getPlayerActivo()
      if (p && p.setVolume) {
        p.setVolume(volume)
        volumenBaseRef.current = volume
      }
    }
  }, [volume])

  // Seek remoto desde movil
  useEffect(() => {
    if (window.electron && window.electron.onMusicSeek) {
      const cleanup = window.electron.onMusicSeek((seconds) => {
        const p = getPlayerActivo()
        if (p && p.seekTo) {
          p.seekTo(seconds, true)
        }
      })
      return cleanup
    }
  }, [])

  // Responder a solicitudes de estado desde el movil
  useEffect(() => {
    if (window.electron && window.electron.onRequestProgress) {
      const cleanup = window.electron.onRequestProgress(() => {
        const p = getPlayerActivo()
        if (p && p.getCurrentTime && p.getDuration && window.electron.sendMusicProgress) {
          try {
            const vd = p.getVideoData ? p.getVideoData() : {}
            const vid = videoIdActualRef.current
            window.electron.sendMusicProgress({
              currentTime: p.getCurrentTime(),
              duration: p.getDuration(),
              title: vd.title || '',
              thumbnail: vid ? `https://img.youtube.com/vi/${vid}/hqdefault.jpg` : '',
              isPlaying: p.getPlayerState ? p.getPlayerState() === 1 : false
            })
          } catch (_) {}
        }
      })
      return cleanup
    }
  }, [])

  // Cancion actual en la UI
  const cancionActual = queue && queue.length > 0
    ? queue.find((t) => t.url === url?.replace(/#t=\d+$/, '')) || queue[0]
    : null

  return (
    <div className="reproductor-redesign">
      {/* Contenedor permanente del player A */}
      <div className="yt-iframe-hidden">
        <div ref={containerARef} id="youtube-player-a"></div>
      </div>
      {/* Contenedor permanente del player B (crossfade) */}
      <div className="yt-iframe-hidden">
        <div ref={containerBRef} id="youtube-player-b"></div>
      </div>

      {/* Portada */}
      <div className="portada-section">
        {thumbnail ? (
          <img src={thumbnail} alt="Portada" className="portada-img" />
        ) : (
          <div className="portada-placeholder">
            <span className="portada-icon">&#9835;</span>
            <span className="portada-text">SIN REPRODUCCION</span>
          </div>
        )}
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
        {playbackSettings && (
          <div className="portada-settings">
            <div
              className={`setting-badge ${playbackSettings.autoplay ? 'active' : ''}`}
              title="Autoplay Sugeridas"
            >
              <span className="setting-icon">&#9658;|</span>
              <span className="setting-label">AUTO</span>
            </div>
            <div
              className={`setting-badge ${playbackSettings.repeatMode !== 'off' ? 'active' : ''}`}
              title={`Repetir: ${playbackSettings.repeatMode}`}
            >
              <span className="setting-icon">&#10227;</span>
              {playbackSettings.repeatMode === 'single' && <span className="setting-sub">1</span>}
            </div>
          </div>
        )}
      </div>

      {/* Cola y Sugerencias */}
      <div className="listas-container">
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

        {suggestedTracks && suggestedTracks.length > 0 && (
          <div className="cola-section sugerencias-section">
            <h3 className="cola-title sugerencias-title">
              <span style={{ color: '#00C6FF' }}>+</span> SUGERENCIAS ({suggestedTracks.length})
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
                  <button className="add-btn" title="Autoplay usara esto si cola termina">+</button>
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
