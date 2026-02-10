import React, { useState, useEffect } from 'react'
import './assets/gamer.css'

function App() {
  const [ip, setIp] = useState('Buscando IP...')
  const [connected, setConnected] = useState(false)

  useEffect(() => {
    // Escuchar IP
    if (window.api && window.api.onSetIP) {
      window.api.onSetIP((value) => setIp(value))
    }
    
    // Escuchar Conexión
    if (window.api && window.api.onClientConnected) {
      window.api.onClientConnected(() => setConnected(true))
    }
  }, [])

  return (
    <div style={{
      height: '100vh',
      display: 'flex',
      flexDirection: 'column',
      alignItems: 'center',
      justifyContent: 'center',
      color: 'white',
      fontFamily: "'Orbitron', 'Segoe UI', sans-serif",
      userSelect: 'none',
      borderRadius: '10px',
      overflow: 'hidden',
      border: '1px solid rgba(255,255,255,0.1)',
      position: 'relative'
    }}>
      <div className="gamer-bg"></div>

      {/* Draggable Header */}
      <div style={{
        position: 'absolute',
        top: 0,
        left: 0,
        right: 0,
        height: '30px',
        WebkitAppRegion: 'drag', 
        zIndex: 10
      }} />

      <h1 className="glow-text" style={{
        margin: '0 0 20px 0',
        fontSize: '2.8rem',
        background: 'linear-gradient(to right, #00c6ff, #0072ff)',
        WebkitBackgroundClip: 'text',
        WebkitTextFillColor: 'transparent',
        fontWeight: '800',
        letterSpacing: '3px'
      }}>
        PlayAudio
      </h1>

      <div className="ip-container" style={{
        background: 'rgba(255,255,255,0.05)',
        padding: '25px',
        borderRadius: '15px',
        border: '1px solid rgba(255,255,255,0.1)',
        backdropFilter: 'blur(10px)',
        textAlign: 'center',
        width: '85%',
        cursor: 'default'
      }}>
        <p style={{ margin: '0 0 10px 0', color: '#00c6ff', fontSize: '0.8rem', letterSpacing: '2px', textTransform: 'uppercase' }}>
          Dirección IP del Servidor
        </p>
        <h2 style={{ 
          margin: 0, 
          fontSize: '2rem', 
          letterSpacing: '3px',
          color: '#fff',
          fontFamily: 'monospace'
        }}>
          {ip}
        </h2>
      </div>

      <div style={{
        marginTop: '40px',
        display: 'flex',
        alignItems: 'center',
        gap: '15px'
      }}>
        <div 
          className={connected ? "pulse-dot" : ""}
          style={{
            width: '15px',
            height: '15px',
            borderRadius: '50%',
            background: connected ? '#00ff88' : '#ff4d4d',
            boxShadow: connected ? '0 0 15px #00ff88' : '0 0 10px #ff4d4d',
            transition: 'all 0.3s ease'
          }} 
        />
        <span style={{ 
          color: connected ? '#00ff88' : '#ff4d4d',
          fontWeight: '600',
          letterSpacing: '2px',
          fontSize: '1.2rem',
          transition: 'all 0.3s ease',
          textShadow: connected ? '0 0 10px rgba(0, 255, 136, 0.5)' : 'none'
        }}>
          {connected ? 'CONECTADO' : 'ESPERANDO...'}
        </span>
      </div>
      
      {connected && (
        <p style={{ marginTop: '15px', fontSize: '0.9rem', color: '#aaa', fontStyle: 'italic', animation: 'fadeIn 1s ease' }}>
          Minimizando ventana...
        </p>
      )}
    </div>
  )
}

export default App
