// Renderiza el splash y lo deja donde lo usa la app del teléfono.
// Usa el FFmpeg/FFprobe instalados con npm (ffmpeg-static, ffprobe-static), así
// no hace falta instalar FFmpeg en el sistema.
//
//   npm run render            -> mi_control_remoto/assets/splash/splash.mp4
//   npm run snapshot          -> fotogramas clave en snapshots/ para revisarlos
import { spawnSync } from 'node:child_process'
import { createRequire } from 'node:module'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

const require = createRequire(import.meta.url)
const aqui = path.dirname(fileURLToPath(import.meta.url))
const ffmpeg = require('ffmpeg-static')
const ffprobe = require('ffprobe-static').path

const env = {
  ...process.env,
  HYPERFRAMES_FFMPEG_PATH: ffmpeg,
  HYPERFRAMES_FFPROBE_PATH: ffprobe,
  HYPERFRAMES_SKIP_SKILLS: '1'
}
const hyperframes = path.join(aqui, 'node_modules', 'hyperframes', 'bin', 'hyperframes.mjs')
const salida = path.join(aqui, '..', '..', 'mi_control_remoto', 'assets', 'splash', 'splash.mp4')

const modo = process.argv[2] || 'render'
const args =
  modo === 'snapshot'
    ? ['snapshot', '--at', '0,0.3,0.45,0.6,0.9,1.2,1.7,2.0,2.85', '-o', 'snapshots']
    : // 60 fps para que se vea fluido; CRF 22 deja el video por debajo de 1 MB
      ['render', '--fps', '60', '--crf', '22', '-o', salida]

const r = spawnSync(process.execPath, [hyperframes, ...args], { cwd: aqui, env, stdio: 'inherit' })
process.exit(r.status ?? 1)
