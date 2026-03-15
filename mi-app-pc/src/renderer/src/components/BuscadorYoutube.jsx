/* eslint-disable react/prop-types */
import { useState, useEffect, useRef } from 'react'
import './BuscadorYoutube.css'

// Duracion de video en formato mm:ss
function formatearDuracion(segundos) {
  if (!segundos || isNaN(segundos)) return '0:00'
  const m = Math.floor(segundos / 60)
  const s = segundos % 60
  return `${m}:${s.toString().padStart(2, '0')}`
}

// Obtiene la miniatura de mejor resolucion disponible
function obtenerMiniatura(thumbnails) {
  if (!thumbnails || thumbnails.length === 0) return ''
  const orden = ['maxresdefault', 'sddefault', 'hqdefault', 'mqdefault', 'default']
  for (const calidad of orden) {
    const thumb = thumbnails.find((t) => t.quality === calidad)
    if (thumb) return thumb.url
  }
  return thumbnails[thumbnails.length - 1]?.url || ''
}

export default function BuscadorYoutube({ onReproducir, onAgregarCola }) {
  const [query, setQuery] = useState('')
  const [resultados, setResultados] = useState([])
  const [cargando, setCargando] = useState(false)
  const [error, setError] = useState('')
  const timerRef = useRef(null)

  // Limpiar timer al desmontar
  useEffect(() => {
    return () => { if (timerRef.current) clearTimeout(timerRef.current) }
  }, [])

  function alCambiarQuery(e) {
    const val = e.target.value
    setQuery(val)
    if (timerRef.current) clearTimeout(timerRef.current)

    if (!val.trim()) {
      setResultados([])
      setError('')
      return
    }

    // Debounce 500ms
    timerRef.current = setTimeout(() => {
      buscar(val)
    }, 500)
  }

  async function buscar(q) {
    setCargando(true)
    setError('')
    setResultados([])

    try {
      // Llamada al proceso main via IPC (sin CORS)
      const respuesta = await window.electron.buscarYoutube(q)

      if (respuesta && respuesta.ok && respuesta.resultados.length > 0) {
        setResultados(respuesta.resultados)
      } else {
        setError('No se encontraron resultados. Intenta con otro termino.')
      }
    } catch (err) {
      console.error('[Buscador] Error:', err)
      setError('Error al buscar. Verifica tu conexion a internet.')
    } finally {
      setCargando(false)
    }
  }

  function manejarReproducir(video) {
    const track = {
      videoId: video.videoId,
      title: video.title,
      author: video.author,
      url: `https://www.youtube.com/watch?v=${video.videoId}`,
      thumbnailUrl: obtenerMiniatura(video.videoThumbnails),
      duration: video.lengthSeconds,
    }
    onReproducir(track)
  }

  function manejarAgregarCola(video) {
    const track = {
      videoId: video.videoId,
      title: video.title,
      author: video.author,
      url: `https://www.youtube.com/watch?v=${video.videoId}`,
      thumbnailUrl: obtenerMiniatura(video.videoThumbnails),
      duration: video.lengthSeconds,
    }
    onAgregarCola(track)
  }

  return (
    <div className="buscador-container">
      <div className="buscador-input-wrap">
        <span className="buscador-icono">
          <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2">
            <circle cx="11" cy="11" r="8" />
            <line x1="21" y1="21" x2="16.65" y2="16.65" />
          </svg>
        </span>
        <input
          type="text"
          className="buscador-input"
          placeholder="Buscar en YouTube..."
          value={query}
          onChange={alCambiarQuery}
          autoFocus
        />
        {query && (
          <button
            className="buscador-limpiar"
            onClick={() => { setQuery(''); setResultados([]); setError('') }}
          >
            x
          </button>
        )}
      </div>

      {cargando && (
        <div className="buscador-estado">
          <div className="buscador-spinner" />
          <span>Buscando...</span>
        </div>
      )}

      {error && !cargando && (
        <div className="buscador-vacio">{error}</div>
      )}

      {!cargando && resultados.length === 0 && !error && query && (
        <div className="buscador-vacio">Escribe para buscar musica en YouTube</div>
      )}

      {!cargando && resultados.length === 0 && !query && (
        <div className="buscador-placeholder">
          <div className="buscador-placeholder-icono">
            <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.5">
              <path d="M9 18V5l12-2v13" />
              <circle cx="6" cy="18" r="3" />
              <circle cx="18" cy="16" r="3" />
            </svg>
          </div>
          <p>Busca cualquier cancion, artista o album de YouTube</p>
        </div>
      )}

      <div className="buscador-resultados">
        {resultados.map((video) => {
          const miniatura = obtenerMiniatura(video.videoThumbnails)
          const duracion = formatearDuracion(video.lengthSeconds)
          return (
            <div key={video.videoId} className="resultado-item">
              <div className="resultado-miniatura">
                {miniatura ? (
                  <img src={miniatura} alt={video.title} loading="lazy" />
                ) : (
                  <div className="resultado-sin-imagen" />
                )}
                <span className="resultado-duracion">{duracion}</span>
              </div>
              <div className="resultado-info">
                <span className="resultado-titulo" title={video.title}>{video.title}</span>
                <span className="resultado-autor">{video.author}</span>
              </div>
              <div className="resultado-acciones">
                <button
                  className="btn-reproducir"
                  onClick={() => manejarReproducir(video)}
                  title="Reproducir ahora"
                >
                  Reproducir
                </button>
                <button
                  className="btn-cola"
                  onClick={() => manejarAgregarCola(video)}
                  title="Agregar a la cola"
                >
                  + Cola
                </button>
              </div>
            </div>
          )
        })}
      </div>
    </div>
  )
}
