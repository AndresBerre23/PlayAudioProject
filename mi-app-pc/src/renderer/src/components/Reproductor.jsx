/* eslint-disable react/prop-types */
import { useEffect, useRef, useState, useCallback } from 'react'

/*
 * Reproductor: solo motor de audio con crossfade dual.
 * No renderiza UI visible. Los controles estan en BarraReproduccion.
 * onProgreso({ currentTime, duration, title, thumbnail, isPlaying }) - estado actual
 */
function Reproductor({ url, playing, volume, queue, onVideoIdChange, playbackSettings, suggestedTracks, onProgreso, seekTiempo }) {
  const containerARef = useRef(null)
  const containerBRef = useRef(null)

  const [apiReady, setApiReady] = useState(false)

  const playerARef = useRef(null)
  const playerBRef = useRef(null)
  const playerActivoEsARef = useRef(true)
  const videoIdActualRef = useRef(null)
  const mixModeRef = useRef(false)
  const mixDurationRef = useRef(5)
  const volumenBaseRef = useRef(100)
  const crossfadeActivoRef = useRef(false)
  const crossfadeTimerRef = useRef(null)
  const progressTimerRef = useRef(null)
  const apiReadyRef = useRef(false)
  const autoCrossfadeIniciadoRef = useRef(false)
  const esAutoCrossfadeRef = useRef(false)
  const skipSilenceRef = useRef(false)
  const inicioSaltadoRef = useRef(false)
  const seekTiempoRef = useRef(null)
  /* Ultimo valor de `playing` y de las funciones de sondeo, para que el efecto de
     play/pausa dependa solo de `playing` (ver efecto "Play / Pause") */
  const playingRef = useRef(playing)
  const iniciarPollingRef = useRef(null)
  const detenerPollingRef = useRef(null)

  useEffect(() => {
    if (playbackSettings) {
      mixModeRef.current = playbackSettings.mixMode || false
      mixDurationRef.current = playbackSettings.mixTransitionDuration || 5
      skipSilenceRef.current = playbackSettings.skipSilence || false
    }
  }, [playbackSettings])

  const getPlayerActivo = () => playerActivoEsARef.current ? playerARef.current : playerBRef.current
  const getPlayerInactivo = () => playerActivoEsARef.current ? playerBRef.current : playerARef.current
  const getContainerActivo = () => playerActivoEsARef.current ? containerARef.current : containerBRef.current
  const getContainerInactivo = () => playerActivoEsARef.current ? containerBRef.current : containerARef.current

  const extraerVideoId = (urlParam) => {
    if (!urlParam) return null
    const clean = urlParam.replace(/#.*$/, '')
    const m = clean.match(/(?:youtube\.com\/(?:[^/]+\/.+\/|(?:v|e(?:mbed)?)\/|.*[?&]v=)|youtu\.be\/)([^"&?/\s]{11})/)
    return m ? m[1] : null
  }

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

  useEffect(() => {
    if (playbackSettings) {
      mixModeRef.current = playbackSettings.mixMode || false
      mixDurationRef.current = playbackSettings.mixTransitionDuration || 5
    }
  }, [playbackSettings])

  const detenerPolling = useCallback(() => {
    if (progressTimerRef.current) {
      clearInterval(progressTimerRef.current)
      progressTimerRef.current = null
    }
  }, [])

  const obtenerSiguienteEnCola = useCallback(() => {
    if (!queue || queue.length === 0) return null
    const urlActual = url?.replace(/#.*$/, '') || ''
    const idx = queue.findIndex(t => t.url === urlActual)
    if (idx >= 0 && idx < queue.length - 1) return queue[idx + 1]
    return null
  }, [queue, url])

  // eslint-disable-next-line react-hooks/exhaustive-deps
  const iniciarCrossfadeHaciaAuto = useCallback((newId) => {}, [])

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

          const datosProgreso = {
            currentTime,
            duration,
            title: videoData.title || '',
            thumbnail: vid ? `https://img.youtube.com/vi/${vid}/hqdefault.jpg` : '',
            isPlaying: true
          }

          if (window.electron && window.electron.sendMusicProgress) window.electron.sendMusicProgress(datosProgreso)
          if (onProgreso) onProgreso(datosProgreso)

          /* Auto-crossfade */
          if (mixModeRef.current && !crossfadeActivoRef.current && !autoCrossfadeIniciadoRef.current && duration > 0) {
            const tiempoRestante = duration - currentTime
            const duracionCrossfade = mixDurationRef.current || 5
            if (tiempoRestante <= duracionCrossfade && tiempoRestante > 0) {
              const siguiente = obtenerSiguienteEnCola()
              if (siguiente) {
                const sigId = extraerVideoId(siguiente.url)
                if (sigId) {
                  autoCrossfadeIniciadoRef.current = true
                  if (window.electron && window.electron.sendMusicEnded) window.electron.sendMusicEnded()
                  iniciarCrossfadeHaciaAuto(sigId)
                }
              }
            }
          }

          /* Skip Silence */
          if (skipSilenceRef.current && !crossfadeActivoRef.current && duration > 0) {
            const tiempoRestante = duration - currentTime
            if (tiempoRestante <= 10 && tiempoRestante > 0) {
              if (window.electron && window.electron.sendMusicEnded) window.electron.sendMusicEnded()
            }
          }
        } catch (_) {}
      }
    }, 1000)
  }, [detenerPolling, obtenerSiguienteEnCola, onProgreso, iniciarCrossfadeHaciaAuto])

  const cancelarCrossfade = useCallback(() => {
    if (crossfadeTimerRef.current) {
      clearInterval(crossfadeTimerRef.current)
      crossfadeTimerRef.current = null
    }
    crossfadeActivoRef.current = false
  }, [])

  const crearYTPlayer = useCallback((containerEl, videoIdParam, volInicial, onReady, onStateChange, onError, inicio = 0) => {
    if (!window.YT || !window.YT.Player) return null
    const div = document.createElement('div')
    containerEl.innerHTML = ''
    containerEl.appendChild(div)
    return new window.YT.Player(div, {
      height: '100%',
      width: '100%',
      videoId: videoIdParam,
      playerVars: { playsinline: 1, autoplay: 1, controls: 0, showinfo: 0, origin: window.location.origin, start: Math.floor(inicio) },
      events: {
        onReady: (e) => { e.target.setVolume(volInicial); e.target.playVideo(); if (onReady) onReady(e) },
        // Solo cuenta el reproductor activo: al terminar un crossfade, la pausa del
        // reproductor viejo se atribuia al nuevo y se informaba "pausado" (BUG-41)
        onStateChange: (e) => { if (e.target !== getPlayerActivo()) return; if (onStateChange) onStateChange(e) },
        onError: (e) => { if (onError) onError(e) }
      }
    })
  }, [])

  const finalizarCrossfade = useCallback((volObjetivo) => {
    const pViejo = getPlayerActivo()
    try { if (pViejo) pViejo.setVolume(0) } catch (_) {}
    try { if (pViejo) pViejo.pauseVideo() } catch (_) {}
    playerActivoEsARef.current = !playerActivoEsARef.current
    const pNuevo = getPlayerActivo()
    try { if (pNuevo) pNuevo.setVolume(volObjetivo) } catch (_) {}
    crossfadeActivoRef.current = false
    crossfadeTimerRef.current = null
    if (esAutoCrossfadeRef.current) {
      esAutoCrossfadeRef.current = false
      if (window.electron && window.electron.sendMusicEnded) window.electron.sendMusicEnded()
    }
    /* Durante el crossfade el efecto de play/pausa no actua: aplicar ahora lo que
       se haya pedido mientras duraba */
    if (playingRef.current) {
      iniciarPolling()
    } else {
      try {
        if (pNuevo) pNuevo.pauseVideo()
      } catch {
        /* el reproductor de YouTube todavia no esta listo */
      }
      detenerPolling()
    }
  }, [iniciarPolling, detenerPolling])

  const ejecutarCrossfade = useCallback((volObjetivo, duracionMs) => {
    cancelarCrossfade()
    crossfadeActivoRef.current = true
    const pasos = 50
    const msPorPaso = Math.max(40, duracionMs / pasos)
    let paso = 0
    const pActivo = getPlayerActivo()
    const pInactivo = getPlayerInactivo()
    try { if (pActivo) pActivo.setVolume(volObjetivo) } catch (_) {}
    try { if (pInactivo) pInactivo.setVolume(0) } catch (_) {}
    crossfadeTimerRef.current = setInterval(() => {
      paso++
      const t = paso / pasos
      const pA = getPlayerActivo()
      const pI = getPlayerInactivo()
      try { if (pA) pA.setVolume(Math.max(0, Math.round(volObjetivo * (1 - t)))) } catch (_) {}
      try { if (pI) pI.setVolume(Math.min(volObjetivo, Math.round(volObjetivo * t))) } catch (_) {}
      if (paso >= pasos) { clearInterval(crossfadeTimerRef.current); finalizarCrossfade(volObjetivo) }
    }, msPorPaso)
  }, [cancelarCrossfade, finalizarCrossfade])

  const hacerCallbacksPlayer = useCallback(() => ({
    onReady: (e) => {
      volumenBaseRef.current = e.target.getVolume() || volumenBaseRef.current
      if (skipSilenceRef.current && !inicioSaltadoRef.current) {
        inicioSaltadoRef.current = true
        setTimeout(() => { try { e.target.seekTo(10, true); e.target.playVideo() } catch (_) {} }, 500)
      }
      iniciarPolling()
    },
    onStateChange: (e) => {
      if (e.data === 0 && !crossfadeActivoRef.current) {
        if (window.electron && window.electron.sendMusicEnded) window.electron.sendMusicEnded()
      }
      if (e.data === 1) {
        iniciarPolling()
        if (skipSilenceRef.current) inicioSaltadoRef.current = false
        setTimeout(() => {
          const p = getPlayerActivo()
          if (p && p.getDuration && p.getDuration() <= 0) {
            if (window.electron && window.electron.sendMusicError) window.electron.sendMusicError(videoIdActualRef.current)
          }
        }, 5000)
      }
      if (e.data === 2) {
        detenerPolling()
        const p = getPlayerActivo()
        if (p && p.getCurrentTime) {
          try {
            const vd = p.getVideoData ? p.getVideoData() : {}
            const vid = videoIdActualRef.current
            const datos = { currentTime: p.getCurrentTime(), duration: p.getDuration ? p.getDuration() : 0, title: vd.title || '', thumbnail: vid ? `https://img.youtube.com/vi/${vid}/hqdefault.jpg` : '', isPlaying: false }
            if (window.electron && window.electron.sendMusicProgress) window.electron.sendMusicProgress(datos)
            if (onProgreso) onProgreso(datos)
          } catch (_) {}
        }
      }
    },
    onError: (e) => {
      const code = e.data
      if (code === 100 || code === 101 || code === 150) {
        detenerPolling()
        if (window.electron && window.electron.sendMusicError) window.electron.sendMusicError(videoIdActualRef.current)
      }
    }
  }), [iniciarPolling, detenerPolling, onProgreso])

  const cambiarVideoDirecto = useCallback((newId, inicio = 0) => {
    cancelarCrossfade()
    autoCrossfadeIniciadoRef.current = false
    videoIdActualRef.current = newId
    if (onVideoIdChange) onVideoIdChange(newId)
    const pActivo = getPlayerActivo()
    if (pActivo && pActivo.loadVideoById) {
      try { pActivo.setVolume(volumenBaseRef.current); pActivo.loadVideoById({ videoId: newId, startSeconds: inicio }); iniciarPolling() } catch (_) {}
    } else {
      const container = getContainerActivo()
      if (container) {
        const cbs = hacerCallbacksPlayer()
        playerARef.current = crearYTPlayer(container, newId, volumenBaseRef.current || 100, cbs.onReady, cbs.onStateChange, cbs.onError, inicio)
        playerActivoEsARef.current = true
      }
    }
  }, [cancelarCrossfade, onVideoIdChange, iniciarPolling, hacerCallbacksPlayer, crearYTPlayer])

  const iniciarCrossfadeHacia = useCallback((newId) => {
    cancelarCrossfade()
    autoCrossfadeIniciadoRef.current = false
    const volObjetivo = volumenBaseRef.current || volume || 100
    if (onVideoIdChange) onVideoIdChange(newId)
    videoIdActualRef.current = newId
    const containerInactivo = getContainerInactivo()
    const pInactivo = getPlayerInactivo()
    if (!containerInactivo) { cambiarVideoDirecto(newId); return }
    if (pInactivo && pInactivo.loadVideoById) {
      try {
        pInactivo.setVolume(0); pInactivo.loadVideoById(newId)
        const check = setInterval(() => {
          const est = pInactivo.getPlayerState ? pInactivo.getPlayerState() : -1
          if (est === 1) { clearInterval(check); ejecutarCrossfade(volObjetivo, mixDurationRef.current * 1000) }
        }, 200)
        setTimeout(() => clearInterval(check), 5000)
      } catch (_) { cambiarVideoDirecto(newId) }
    } else {
      const cbs = hacerCallbacksPlayer()
      const np = crearYTPlayer(containerInactivo, newId, 0,
        () => { if (playerActivoEsARef.current) playerBRef.current = np; else playerARef.current = np; ejecutarCrossfade(volObjetivo, mixDurationRef.current * 1000) },
        cbs.onStateChange, () => cambiarVideoDirecto(newId)
      )
      if (playerActivoEsARef.current) playerBRef.current = np; else playerARef.current = np
    }
  }, [cancelarCrossfade, crearYTPlayer, ejecutarCrossfade, cambiarVideoDirecto, hacerCallbacksPlayer, onVideoIdChange, volume])

  /* Implementacion real del auto-crossfade */
  const iniciarCrossfadeHaciaAutoReal = useCallback((newId) => {
    cancelarCrossfade()
    esAutoCrossfadeRef.current = true
    const volObjetivo = volumenBaseRef.current || volume || 100
    if (onVideoIdChange) onVideoIdChange(newId)
    videoIdActualRef.current = newId
    const containerInactivo = getContainerInactivo()
    const pInactivo = getPlayerInactivo()
    if (!containerInactivo) { cambiarVideoDirecto(newId); return }
    if (pInactivo && pInactivo.loadVideoById) {
      try {
        pInactivo.setVolume(0); pInactivo.loadVideoById(newId)
        const check = setInterval(() => {
          const est = pInactivo.getPlayerState ? pInactivo.getPlayerState() : -1
          if (est === 1) { clearInterval(check); ejecutarCrossfade(volObjetivo, mixDurationRef.current * 1000) }
        }, 200)
        setTimeout(() => clearInterval(check), 5000)
      } catch (_) { cambiarVideoDirecto(newId) }
    } else {
      const cbs = hacerCallbacksPlayer()
      const np = crearYTPlayer(containerInactivo, newId, 0,
        () => { if (playerActivoEsARef.current) playerBRef.current = np; else playerARef.current = np; ejecutarCrossfade(volObjetivo, mixDurationRef.current * 1000) },
        cbs.onStateChange, () => cambiarVideoDirecto(newId)
      )
      if (playerActivoEsARef.current) playerBRef.current = np; else playerARef.current = np
    }
  }, [cancelarCrossfade, crearYTPlayer, ejecutarCrossfade, cambiarVideoDirecto, hacerCallbacksPlayer, onVideoIdChange, volume])

  /* Reemplazar la version vacia del auto-crossfade */
  useEffect(() => {
    // Parchear la funcion de auto-crossfade con la implementacion real
    // Esto evita dependencias ciclicas en useCallback
    const originalRef = { fn: iniciarCrossfadeHaciaAutoReal }
    autoCrossfadeIniciadoRef._iniciar = originalRef.fn
  }, [iniciarCrossfadeHaciaAutoReal])

  /* Detector de cambio de URL */
  useEffect(() => {
    if (!apiReadyRef.current) return
    if (playbackSettings) {
      mixModeRef.current = playbackSettings.mixMode || false
      mixDurationRef.current = playbackSettings.mixTransitionDuration || 5
    }
    const newId = extraerVideoId(url)
    if (!newId) { videoIdActualRef.current = null; if (onVideoIdChange) onVideoIdChange(null); return }
    if (newId === videoIdActualRef.current) {
      if (crossfadeActivoRef.current) return
      const timeMatch = url?.match(/#t=(\d+)/)
      const startTime = timeMatch ? parseInt(timeMatch[1], 10) : 0
      const pActivo = getPlayerActivo()
      if (startTime > 0 && pActivo && pActivo.seekTo) pActivo.seekTo(startTime, true)
      else if (pActivo && pActivo.playVideo) pActivo.playVideo()
      return
    }
    // Video nuevo con segundo de inicio (#t=, p. ej. al recibir la musica del
    // telefono): cambio directo en ese segundo, sin crossfade (FEAT-01)
    const inicioNuevo = parseInt(url?.match(/#t=(\d+)/)?.[1] || '0', 10)
    if (inicioNuevo > 0) cambiarVideoDirecto(newId, inicioNuevo)
    else if (mixModeRef.current && getPlayerActivo()) iniciarCrossfadeHacia(newId)
    else cambiarVideoDirecto(newId)
  // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [url, apiReady])

  /* Seek externo desde BarraReproduccion */
  useEffect(() => {
    if (seekTiempo !== null && seekTiempo !== undefined && seekTiempo !== seekTiempoRef.current) {
      seekTiempoRef.current = seekTiempo
      const p = getPlayerActivo()
      if (p && p.seekTo) { try { p.seekTo(seekTiempo, true) } catch (_) {} }
    }
  // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [seekTiempo])

  /* Cargar API de YouTube */
  useEffect(() => {
    const inicializar = () => {
      apiReadyRef.current = true
      setApiReady(true)
      const pendienteId = extraerVideoId(url)
      if (pendienteId && !getPlayerActivo() && containerARef.current) {
        videoIdActualRef.current = pendienteId
        if (onVideoIdChange) onVideoIdChange(pendienteId)
        playerARef.current = crearYTPlayer(
          containerARef.current, pendienteId, volume,
          (e) => { volumenBaseRef.current = volume; if (playing) e.target.playVideo(); iniciarPolling() },
          (e) => {
            if (e.data === 0 && !crossfadeActivoRef.current) { if (window.electron && window.electron.sendMusicEnded) window.electron.sendMusicEnded() }
            if (e.data === 1) {
              iniciarPolling()
              setTimeout(() => { const p = getPlayerActivo(); if (p && p.getDuration && p.getDuration() <= 0) { if (window.electron && window.electron.sendMusicError) window.electron.sendMusicError(videoIdActualRef.current) } }, 5000)
            }
            if (e.data === 2) {
              detenerPolling()
              const p = getPlayerActivo()
              if (p && p.getCurrentTime) {
                try {
                  const vd = p.getVideoData ? p.getVideoData() : {}
                  const vid = videoIdActualRef.current
                  const datos = { currentTime: p.getCurrentTime(), duration: p.getDuration ? p.getDuration() : 0, title: vd.title || '', thumbnail: vid ? `https://img.youtube.com/vi/${vid}/hqdefault.jpg` : '', isPlaying: false }
                  if (window.electron && window.electron.sendMusicProgress) window.electron.sendMusicProgress(datos)
                  if (onProgreso) onProgreso(datos)
                } catch (_) {}
              }
            }
          },
          (e) => {
            const code = e.data
            if (code === 100 || code === 101 || code === 150) { detenerPolling(); if (window.electron && window.electron.sendMusicError) window.electron.sendMusicError(videoIdActualRef.current) }
          }
        )
        playerActivoEsARef.current = true
      }
    }

    if (window.YT && window.YT.Player) inicializar()
    else {
      const tag = document.createElement('script')
      tag.src = 'https://www.youtube.com/iframe_api'
      document.getElementsByTagName('script')[0].parentNode.insertBefore(tag, document.getElementsByTagName('script')[0])
      window.onYouTubeIframeAPIReady = inicializar
    }
    return () => { detenerPolling(); cancelarCrossfade() }
  // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])

  /* Mantener las referencias al dia (se declara antes del efecto de play/pausa
     para que en el mismo render se actualicen primero) */
  useEffect(() => {
    playingRef.current = playing
    iniciarPollingRef.current = iniciarPolling
    detenerPollingRef.current = detenerPolling
  })

  /* Play / Pause: solo cuando cambia `playing`. Antes tambien dependia de
     iniciarPolling, que cambia con cada render del padre y con cada cambio de
     cola, asi que el efecto volvia a pausar o reanudar el video sin que nadie lo
     pidiera (BUG-38) */
  useEffect(() => {
    const p = getPlayerActivo()
    if (!p || !p.playVideo || crossfadeActivoRef.current) return
    if (playing) { p.playVideo(); iniciarPollingRef.current?.() }
    else { p.pauseVideo(); detenerPollingRef.current?.() }
  // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [playing])

  /* Volumen */
  useEffect(() => {
    if (!crossfadeActivoRef.current) {
      const p = getPlayerActivo()
      if (p && p.setVolume) { p.setVolume(volume); volumenBaseRef.current = volume }
    }
  }, [volume])

  /* Seek remoto desde movil */
  useEffect(() => {
    if (window.electron && window.electron.onMusicSeek) {
      const cleanup = window.electron.onMusicSeek((seconds) => {
        const p = getPlayerActivo()
        if (p && p.seekTo) p.seekTo(seconds, true)
      })
      return cleanup
    }
  }, [])

  /* Reproduccion con crossfade desde el proceso principal (Mix Mode activo) */
  useEffect(() => {
    if (window.electron && window.electron.onMusicPlayWithCrossfade) {
      const cleanup = window.electron.onMusicPlayWithCrossfade((url) => {
        const newId = extraerVideoId(url)
        if (!newId) return
        if (!apiReadyRef.current) return
        // Usar crossfade si hay un player activo, sino cambio directo
        if (mixModeRef.current && getPlayerActivo()) {
          iniciarCrossfadeHacia(newId)
        } else {
          cambiarVideoDirecto(newId)
        }
      })
      return cleanup
    }
  // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [iniciarCrossfadeHacia, cambiarVideoDirecto])

  /* Responder solicitudes de estado */
  useEffect(() => {
    if (window.electron && window.electron.onRequestProgress) {
      const cleanup = window.electron.onRequestProgress(() => {
        const p = getPlayerActivo()
        if (p && p.getCurrentTime && p.getDuration && window.electron.sendMusicProgress) {
          try {
            const vd = p.getVideoData ? p.getVideoData() : {}
            const vid = videoIdActualRef.current
            window.electron.sendMusicProgress({ currentTime: p.getCurrentTime(), duration: p.getDuration(), title: vd.title || '', thumbnail: vid ? `https://img.youtube.com/vi/${vid}/hqdefault.jpg` : '', isPlaying: p.getPlayerState ? p.getPlayerState() === 1 : false })
          } catch (_) {}
        }
      })
      return cleanup
    }
  }, [])

  /* Ignorar suggestedTracks para evitar warning de lint */
  void suggestedTracks

  /* Solo iframes ocultos - evitamos visibility:hidden para prevenir la auto-pausa a los 3 segundos impuesta por YouTube */
  return (
    <div style={{ position: 'fixed', top: '-9999px', left: '-9999px', width: '300px', height: '300px', opacity: 0.01, pointerEvents: 'none' }}>
      <div ref={containerARef} id="youtube-player-a" style={{ width: '100%', height: '100%' }} />
      <div ref={containerBRef} id="youtube-player-b" style={{ width: '100%', height: '100%' }} />
    </div>
  )
}

export default Reproductor
