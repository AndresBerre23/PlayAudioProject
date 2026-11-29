# Documentación de PlayAudio

Carpeta de contexto del proyecto. Sirve para saber **cómo funciona hoy**, **qué falta** y **qué se ha cambiado**, sin tener que releer todo el código.

| Archivo | Para qué sirve |
|---|---|
| [ANALISIS.md](ANALISIS.md) | Cómo funcionan hoy las dos apps, problemas encontrados por área y diseño propuesto (segundo plano, control mientras juegas, splash animado). |
| [PENDIENTES.md](PENDIENTES.md) | Lista de trabajo: bugs a arreglar, mejoras y funciones nuevas, con ID, prioridad y estado. |
| [DECISION_MOTOR_AUDIO.md](DECISION_MOTOR_AUDIO.md) | Por qué el teléfono usará el reproductor oficial de YouTube en un WebView como motor de audio (pruebas de BUG-39). |
| [prototipos/](prototipos/README.md) | Código de los prototipos y scripts usados en las investigaciones. |
| [PROTOCOLO.md](PROTOCOLO.md) | Catálogo de mensajes UDP / WebSocket / IPC entre teléfono, proceso principal de Electron y renderer. |
| [CHANGELOG.md](CHANGELOG.md) | Registro de cambios hechos, con fecha y el ID del pendiente que resuelven. |

## Proyectos

- `mi_control_remoto/`: app móvil en Flutter (Android). Reproduce música en el teléfono (modo local) o controla la PC (modo remoto).
- `mi-app-pc/`: app de escritorio en Electron + React. Reproduce en la PC y expone un servidor WebSocket para el teléfono.

## Cómo usar estos archivos

1. Antes de empezar un ítem, cambia su estado en [PENDIENTES.md](PENDIENTES.md) a 🔄.
2. Al terminarlo, márcalo ✅ y añade una entrada en [CHANGELOG.md](CHANGELOG.md) con el ID (por ejemplo `BUG-01`).
3. Si cambias un mensaje entre apps, actualiza [PROTOCOLO.md](PROTOCOLO.md) en el mismo cambio.
4. Si aparece un problema nuevo, agrégalo a PENDIENTES con el siguiente ID libre. No reutilices IDs.

Leyenda de estados: ⬜ pendiente · 🔄 en progreso o hecho en parte · 🧪 hecho en código, falta probarlo en el teléfono o la PC · ✅ hecho y probado · ⏸️ descartado o pospuesto.

Prioridades: **P0** rompe el flujo principal · **P1** importante · **P2** mejora notable · **P3** opcional.
