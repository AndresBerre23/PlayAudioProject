/* eslint-disable react/prop-types */
import { useState } from 'react'
import './BarraReproduccion.css'

/*
 * Barra fija inferior con:
 * - Portada como fondo degradado
 * - Play/pause, anterior, siguiente, tiempo, repeticion, volumen, cola
 * - Boton Video Fondo
 * - Clic en zona libre -> Modo Foco (cancion en pantalla completa)
 */
function BarraReproduccion({
  cancionActual,
  reproduciendo,
  progreso,
  duracion,
  repeticion,
  volumen,
  onTogglePlay,
  onSiguiente,
  onAnterior,
  onCambiarRepeticion,
  onCambiarVolumen,
  onSeeked,
  onToggleCola,
  colaAbierta,
  cantidadCola,
  videoFondoActivo,
  onToggleVideoFondo,
}) {
  const [modoFoco, setModoFoco] = useState(false)

  /* Formatear segundos a mm:ss */
  const formatearTiempo = (seg) => {
    if (!seg || isNaN(seg)) return '0:00'
    const m = Math.floor(seg / 60)
    const s = Math.floor(seg % 60)
    return `${m}:${s.toString().padStart(2, '0')}`
  }

  /* Porcentaje para la barra de progreso */
  const porcentaje = duracion > 0 ? Math.min((progreso / duracion) * 100, 100) : 0

  /* Seek al hacer clic en la barra */
  const alClickProgreso = (e) => {
    if (!duracion) return
    const rect = e.currentTarget.getBoundingClientRect()
    const x = e.clientX - rect.left
    const ratio = Math.max(0, Math.min(1, x / rect.width))
    onSeeked(ratio * duracion)
  }

  /* Icono de repeticion */
  const iconoRepeticion = () => {
    if (repeticion === 'single') return <><span>&#10227;</span><span className="barra-rep-1">1</span></>
    return <span>&#10227;</span>
  }

  /* URL de la miniatura de la cancion actual */
  const miniatura = cancionActual
    ? (cancionActual.thumbnailUrl || cancionActual.miniatura || `https://img.youtube.com/vi/${cancionActual.videoId}/hqdefault.jpg`)
    : null

  /* Abrir modo foco solo si el clic NO fue en un control */
  const alClickBarra = (e) => {
    if (e.target.closest('button, input, .barra-progreso-wrap, .barra-volumen')) return
    if (cancionActual) setModoFoco(true)
  }

  return (
    <>
      {/* --- MODO FOCO --- */}
      {modoFoco && (
        <div className="modo-foco-overlay" onClick={() => setModoFoco(false)}>
          {miniatura && (
            <div className="foco-fondo" style={{ backgroundImage: `url(${miniatura})` }} />
          )}
          <div className="foco-contenido" onClick={(e) => e.stopPropagation()}>
            {/* Cover grande */}
            <div className="foco-cover-wrap">
              {miniatura ? (
                <img src={miniatura} alt={cancionActual?.title} className="foco-cover-img" />
              ) : (
                <div className="foco-cover-placeholder" />
              )}
            </div>

            {/* Info */}
            <div className="foco-info">
              <span className="foco-titulo">{cancionActual?.title || 'Sin cancion'}</span>
              <span className="foco-autor">{cancionActual?.author || ''}</span>
            </div>

            {/* Progreso grande */}
            <div className="foco-progreso-wrap" onClick={alClickProgreso}>
              <div className="foco-progreso-track">
                <div className="foco-progreso-fill" style={{ width: `${porcentaje}%` }} />
                <div className="foco-progreso-thumb" style={{ left: `${porcentaje}%` }} />
              </div>
              <div className="foco-tiempos">
                <span>{formatearTiempo(progreso)}</span>
                <span>{formatearTiempo(duracion)}</span>
              </div>
            </div>

            {/* Controles grandes */}
            <div className="foco-controles">
              <button className="foco-ctrl" onClick={onAnterior}>&#9664;&#9664;</button>
              <button className="foco-ctrl play" onClick={onTogglePlay}>
                {reproduciendo ? <span>&#9646;&#9646;</span> : <span>&#9654;</span>}
              </button>
              <button className="foco-ctrl" onClick={onSiguiente}>&#9654;&#9654;</button>
            </div>

            {/* Volumen en foco */}
            <div className="foco-volumen">
              <span>&#128266;</span>
              <input
                type="range" min="0" max="100" value={volumen}
                onChange={(e) => onCambiarVolumen(Number(e.target.value))}
                className="foco-vol-slider"
              />
              <span>{volumen}%</span>
            </div>

            {/* Cerrar */}
            <button className="foco-cerrar" onClick={() => setModoFoco(false)}>&#10005;</button>
          </div>
        </div>
      )}

      {/* --- BARRA INFERIOR --- */}
      <div
        className="barra-reproduccion"
        style={miniatura ? { '--barra-thumb': `url(${miniatura})` } : {}}
        onClick={alClickBarra}
      >
        {/* Fondo con portada difuminada */}
        {miniatura && (
          <div className="barra-fondo-cover" style={{ backgroundImage: `url(${miniatura})` }} />
        )}

        {/* Barra de progreso */}
        <div className="barra-progreso-wrap" onClick={alClickProgreso} title="Ir a posicion">
          <div className="barra-progreso-track">
            <div className="barra-progreso-fill" style={{ width: `${porcentaje}%` }} />
            <div className="barra-progreso-thumb" style={{ left: `${porcentaje}%` }} />
          </div>
        </div>

        {/* Fila de controles */}
        <div className="barra-controles">
          {/* Miniatura + info */}
          <div className="barra-info">
            {cancionActual ? (
              <>
                <img
                  src={miniatura}
                  alt=""
                  className="barra-thumb"
                />
                <div className="barra-meta">
                  <span className="barra-titulo">{cancionActual.title}</span>
                  <span className="barra-autor">{cancionActual.author}</span>
                </div>
              </>
            ) : (
              <div className="barra-sin-cancion">Sin reproduccion activa</div>
            )}
          </div>

          {/* Controles centrales */}
          <div className="barra-centro">
            <button className="barra-ctrl" onClick={onAnterior} title="Anterior">
              &#9664;&#9664;
            </button>
            <button className="barra-ctrl play" onClick={onTogglePlay} title={reproduciendo ? 'Pausar' : 'Reproducir'}>
              {reproduciendo ? <span>&#9646;&#9646;</span> : <span>&#9654;</span>}
            </button>
            <button className="barra-ctrl" onClick={onSiguiente} title="Siguiente">
              &#9654;&#9654;
            </button>
            <span className="barra-tiempo">
              {formatearTiempo(progreso)} / {formatearTiempo(duracion)}
            </span>
          </div>

          {/* Controles derechos */}
          <div className="barra-derecha">
            {/* Repeticion */}
            <button
              className={`barra-ctrl-txt ${repeticion !== 'none' ? 'activo' : ''}`}
              onClick={onCambiarRepeticion}
              title={`Repeticion: ${repeticion}`}
            >
              {iconoRepeticion()}
            </button>

            {/* Video Fondo */}
            <button
              className={`barra-ctrl-txt video-fondo-btn ${videoFondoActivo ? 'activo' : ''}`}
              onClick={onToggleVideoFondo}
              title="Video como fondo"
            >
              <svg viewBox="0 0 24 24" width="14" height="14" fill="none" stroke="currentColor" strokeWidth="2">
                <rect x="2" y="6" width="20" height="12" rx="2" />
                <polygon points="10,9 16,12 10,15" fill="currentColor" />
              </svg>
              <span>VID</span>
            </button>

            {/* Volumen */}
            <div className="barra-volumen">
              <span className="barra-vol-icon">&#128266;</span>
              <input
                type="range"
                min="0"
                max="100"
                value={volumen}
                onChange={(e) => onCambiarVolumen(Number(e.target.value))}
                className="barra-vol-slider"
                title={`Volumen: ${volumen}%`}
              />
              <span className="barra-vol-val">{volumen}%</span>
            </div>

            {/* Boton cola */}
            <button
              className={`barra-ctrl-txt cola-btn ${colaAbierta ? 'activo' : ''}`}
              onClick={onToggleCola}
              title="Cola de reproduccion"
            >
              &#9776;
              {cantidadCola > 0 && <span className="cola-cnt">{cantidadCola}</span>}
            </button>
          </div>
        </div>
      </div>
    </>
  )
}

export default BarraReproduccion
