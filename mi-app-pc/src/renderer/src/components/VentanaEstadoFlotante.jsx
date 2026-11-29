/* eslint-disable react/prop-types */
import { useEffect, useRef, useState } from 'react'
import QRCode from 'qrcode'
import './VentanaEstadoFlotante.css'

/* Ventana flotante con el estado de conexion PC-movil */
function VentanaEstadoFlotante({ ip, status, appStatus, onCargarConfianza, onDesconectar }) {
  const [visible, setVisible] = useState(false)
  const ocultarTimerRef = useRef(null)
  const [emparejamiento, setEmparejamiento] = useState(null)
  const [qr, setQr] = useState('')

  /* QR de emparejamiento (FEAT-04): ip, puerto y codigo de un solo uso */
  useEffect(() => {
    const aplicar = async (datos) => {
      if (!datos) return
      setEmparejamiento(datos)
      const enlace = `playaudio://emparejar?ip=${datos.ip}&puerto=${datos.puerto}&codigo=${datos.codigo}`
      try {
        setQr(await QRCode.toDataURL(enlace, { margin: 1, width: 180 }))
      } catch {
        setQr('')
      }
    }
    window.electron?.getDatosEmparejamiento?.().then(aplicar)
    return window.electron?.onDatosEmparejamiento?.(aplicar)
  }, [])

  const mostrar = () => {
    if (ocultarTimerRef.current) clearTimeout(ocultarTimerRef.current)
    setVisible(true)
  }

  const iniciarOcultamiento = () => {
    ocultarTimerRef.current = setTimeout(() => setVisible(false), 200)
  }

  const estaConectado = status.includes('Conectado')

  return (
    <div className="estado-flotante-wrapper">
      {/* Boton en la top-bar */}
      <button
        className={`estado-btn ${estaConectado ? 'conectado' : ''}`}
        onMouseEnter={mostrar}
        onMouseLeave={iniciarOcultamiento}
        title="Ver estado del sistema"
      >
        <span className={`estado-btn-dot ${estaConectado ? 'activo' : ''}`} />
        <span className="estado-btn-text">ESTADO</span>
        {appStatus.connectedClients > 0 && (
          <span className="estado-btn-badge">{appStatus.connectedClients}</span>
        )}
      </button>

      {/* Ventana flotante */}
      {visible && (
        <div
          className="estado-panel"
          onMouseEnter={mostrar}
          onMouseLeave={iniciarOcultamiento}
        >
          {/* Linea de color superior */}
          <div className="estado-panel-line" />

          <h4 className="estado-panel-title">ESTADO DEL SISTEMA</h4>

          {/* IP */}
          <div className="estado-ip-box">
            <span className="estado-ip-label">IP DEL SERVIDOR</span>
            <span className="estado-ip-value">{ip}</span>
          </div>

          {/* Conexion */}
          <div className={`estado-conexion ${estaConectado ? 'activo' : ''}`}>
            <span className={`estado-indicador ${estaConectado ? 'activo' : ''}`} />
            <span>{status}</span>
          </div>

          <p className="estado-hint">
            {estaConectado
              ? `${appStatus.connectedClients} dispositivo(s) conectado(s). Cola: ${appStatus.queueSize} canciones.`
              : 'Escanea el codigo QR con la app movil para conectar.'}
          </p>

          {/* QR de emparejamiento */}
          {qr && emparejamiento && (
            <div className="estado-qr">
              <img src={qr} alt="Codigo QR para emparejar el telefono" />
              <span className="estado-qr-codigo">{emparejamiento.codigo}</span>
              <span className="estado-qr-ayuda">Valido para un telefono</span>
            </div>
          )}

          {/* Botones de accion */}
          <div className="estado-acciones">
            <button
              className="estado-accion-btn"
              onClick={() => window.open('https://drive.google.com/drive/folders/1O7bVjr0EmGZsUKWMAd-sUzAo4E-X0dwL?usp=sharing', '_blank')}
            >
              <span>&#11015;</span> DESCARGAR APP MOVIL
            </button>

            <button className="estado-accion-btn confianza" onClick={onCargarConfianza}>
              &#9881; DISPOSITIVOS DE CONFIANZA
            </button>

            {appStatus.connectedClients > 0 && (
              <button className="estado-accion-btn desconectar" onClick={onDesconectar}>
                DESCONECTAR TODO ({appStatus.connectedClients})
              </button>
            )}
          </div>
        </div>
      )}
    </div>
  )
}

export default VentanaEstadoFlotante
