/* eslint-disable react/prop-types */
import { useState } from 'react'
import './PanelCola.css'

/*
 * Panel lateral deslizante: cola de reproduccion y sugerencias de la PC.
 * Permite agregar sugeridas a la cola, toggle de autoplay y recargar sugeridas.
 */
function PanelCola({ cola, sugerencias, urlActual, visible, onCerrar, onReproducir, onEliminar, onAgregarSugerida, autoplaySugeridas, onToggleAutoplay, onRecargarSugeridas, onLimpiarCola }) {
  const urlActualLimpia = urlActual?.replace(/#t=\d+$/, '') || ''
  const [mostrarCola, setMostrarCola] = useState(true)
  const [mostrarSugeridas, setMostrarSugeridas] = useState(true)

  return (
    <>
      {visible && (
        <div className="cola-overlay" onClick={onCerrar} />
      )}

      <div className={`cola-panel ${visible ? 'abierto' : ''}`}>
        <div className="cola-panel-header">
          <h3 className="cola-panel-titulo">COLA DE REPRODUCCION</h3>
          <div className="cola-panel-acciones">
            {/* Toggle de autoplay sugeridas */}
            <button
              className={`cola-panel-autoplay-btn ${autoplaySugeridas ? 'activo' : ''}`}
              onClick={onToggleAutoplay}
              title={autoplaySugeridas ? 'Desactivar autoplay sugeridas' : 'Activar autoplay sugeridas'}
            >
              {autoplaySugeridas ? 'AUTO ON' : 'AUTO OFF'}
            </button>
          </div>
          <button className="cola-panel-cerrar" onClick={onCerrar}>&#10005;</button>
        </div>

        <div className="cola-panel-contenido">
          {/* Seccion Cola de Reproduccion Toggleable */}
          <div className="cola-panel-seccion-header" onClick={() => setMostrarCola(!mostrarCola)}>
             <span>COLA DE REPRODUCCIÓN ({cola.length})</span>
             <div className="cola-panel-seccion-acciones">
                {cola.length > 0 && onLimpiarCola && (
                  <button 
                    className="cola-panel-limpiar-btn" 
                    onClick={(e) => { e.stopPropagation(); onLimpiarCola(); }}
                    title="Limpiar cola"
                  >
                    Limpiar
                  </button>
                )}
                <span className="cola-panel-toggle-icon">{mostrarCola ? '▼' : '▶'}</span>
             </div>
          </div>
          
          {mostrarCola && (
            cola.length === 0 ? (
              <div className="cola-panel-vacia">
                <span>&#9654;</span>
                <p>La cola esta vacia</p>
                <small>Busca y agrega canciones para reproducir</small>
              </div>
            ) : (
              <div className="cola-panel-lista">
                {cola.map((track, idx) => {
                  const esActual = track.url === urlActualLimpia
                  return (
                    <div
                      key={`${track.videoId}-${idx}`}
                      className={`cola-panel-item ${esActual ? 'activa' : ''}`}
                    >
                      <span className="cola-panel-num">{idx + 1}</span>
                      <img
                        src={track.thumbnailUrl || `https://img.youtube.com/vi/${track.videoId}/default.jpg`}
                        alt=""
                        className="cola-panel-thumb"
                      />
                      <div className="cola-panel-info" onClick={() => onReproducir(track)}>
                        <span className="cola-panel-titulo-track">{track.title}</span>
                        <span className="cola-panel-autor">{track.author}</span>
                      </div>
                      {esActual && <span className="cola-panel-activa-badge">&#9654;</span>}
                      {!esActual && (
                        <button
                          className="cola-panel-eliminar"
                          onClick={() => onEliminar(idx)}
                          title="Quitar de la cola"
                        >
                          &#10005;
                        </button>
                      )}
                    </div>
                  )
                })}
              </div>
            )
          )}

          {/* Sugerencias Toggleable */}
          {sugerencias && sugerencias.length > 0 && (
            <>
              <div className="cola-panel-seccion-header" onClick={() => setMostrarSugeridas(!mostrarSugeridas)}>
                <span>SUGERENICAS ({sugerencias.length})</span>
                <div className="cola-panel-seccion-acciones">
                  {onRecargarSugeridas && (
                    <button className="cola-panel-recargar-btn" onClick={(e) => { e.stopPropagation(); onRecargarSugeridas(); }} title="Recargar sugeridas">
                      &#8635;
                    </button>
                  )}
                  <span className="cola-panel-toggle-icon">{mostrarSugeridas ? '▼' : '▶'}</span>
                </div>
              </div>
              
              {mostrarSugeridas && (
                <div className="cola-panel-lista sugeridas-lista">
                  {sugerencias.map((track, idx) => (
                    <div
                      key={`sug-${track.videoId}-${idx}`}
                      className="cola-panel-item sugerida"
                    >
                      <img
                        src={track.thumbnailUrl || `https://img.youtube.com/vi/${track.videoId}/default.jpg`}
                        alt=""
                        className="cola-panel-thumb"
                      />
                      <div className="cola-panel-info">
                        <span className="cola-panel-titulo-track">{track.title}</span>
                        <span className="cola-panel-autor">{track.author}</span>
                      </div>
                      <button
                        className="cola-panel-agregar-btn"
                        onClick={() => onAgregarSugerida ? onAgregarSugerida(track) : onReproducir(track)}
                        title="Agregar a la cola"
                      >
                        +
                      </button>
                    </div>
                  ))}
                </div>
              )}
            </>
          )}
        </div>
      </div>
    </>
  )
}

export default PanelCola
