/* eslint-disable react/prop-types */
import { useRef, useState } from 'react'
import './VentanaAjustesFlotante.css'

/* Ventana flotante con los ajustes de reproduccion (Mix Mode, Silencios, etc) */
function VentanaAjustesFlotante({ playbackSettings }) {
  const [visible, setVisible] = useState(false)
  const ocultarTimerRef = useRef(null)

  const mostrar = () => {
    if (ocultarTimerRef.current) clearTimeout(ocultarTimerRef.current)
    setVisible(true)
  }

  const iniciarOcultamiento = () => {
    ocultarTimerRef.current = setTimeout(() => setVisible(false), 200)
  }

  const updateSetting = (key, value) => {
    if (window.electron?.setPlaybackSettings) {
      window.electron.setPlaybackSettings({ [key]: value })
    }
  }

  const mixMode = playbackSettings?.mixMode ?? true
  const skipSilence = playbackSettings?.skipSilence ?? true
  const autoplay = playbackSettings?.autoplay ?? true
  const teclasMultimedia = playbackSettings?.teclasMultimedia ?? true
  const iniciarConWindows = playbackSettings?.iniciarConWindows ?? false

  return (
    <div className="ajustes-flotante-wrapper">
      {/* Boton en la top-bar */}
      <button
        className={`ajustes-btn ${visible ? 'activo' : ''}`}
        onMouseEnter={mostrar}
        onMouseLeave={iniciarOcultamiento}
        title="Ajustes de Reproducción"
      >
        <span className="ajustes-btn-icon">&#9881;</span>
        <span className="ajustes-btn-text">AJUSTES</span>
      </button>

      {/* Ventana flotante */}
      {visible && (
        <div
          className="ajustes-panel"
          onMouseEnter={mostrar}
          onMouseLeave={iniciarOcultamiento}
        >
          {/* Linea de color superior */}
          <div className="ajustes-panel-line" />

          <h4 className="ajustes-panel-title">CONFIGURACIÓN</h4>

          <div className="ajuste-item">
            <span className="ajuste-label">Transición Suave (Mix)</span>
            <label className="ajuste-switch">
              <input
                type="checkbox"
                checked={mixMode}
                onChange={(e) => updateSetting('mixMode', e.target.checked)}
              />
              <span className="ajuste-slider round"></span>
            </label>
          </div>

          <div className="ajuste-item">
            <span className="ajuste-label">Omitir Silencios</span>
            <label className="ajuste-switch">
              <input
                type="checkbox"
                checked={skipSilence}
                onChange={(e) => updateSetting('skipSilence', e.target.checked)}
              />
              <span className="ajuste-slider round"></span>
            </label>
          </div>

          <div className="ajuste-item">
            <span className="ajuste-label">Cola Automática</span>
            <label className="ajuste-switch">
              <input
                type="checkbox"
                checked={autoplay}
                onChange={(e) => updateSetting('autoplay', e.target.checked)}
              />
              <span className="ajuste-slider round"></span>
            </label>
          </div>
          
          <div
            className="ajuste-item"
            title="Play/pausa, siguiente y anterior del teclado. Mientras esté activo, otras apps (como Spotify) no reciben esas teclas."
          >
            <span className="ajuste-label">Teclas multimedia</span>
            <label className="ajuste-switch">
              <input
                type="checkbox"
                checked={teclasMultimedia}
                onChange={(e) => updateSetting('teclasMultimedia', e.target.checked)}
              />
              <span className="ajuste-slider round"></span>
            </label>
          </div>

          <div
            className="ajuste-item"
            title="Arranca oculta en la bandeja al iniciar sesión (solo en la app instalada)."
          >
            <span className="ajuste-label">Iniciar con Windows</span>
            <label className="ajuste-switch">
              <input
                type="checkbox"
                checked={iniciarConWindows}
                onChange={(e) => updateSetting('iniciarConWindows', e.target.checked)}
              />
              <span className="ajuste-slider round"></span>
            </label>
          </div>

          <p className="ajustes-hint">
            Atajos (funcionan dentro del juego): Ctrl+Alt+P reproducir/pausar, Ctrl+Alt+Izq/Der
            anterior/siguiente, Ctrl+Alt+Arriba/Abajo volumen de la música. Cerrar la ventana la deja
            en la bandeja.
          </p>
        </div>
      )}
    </div>
  )
}

export default VentanaAjustesFlotante
