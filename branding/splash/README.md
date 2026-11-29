# Splash animado de PlayAudio (FEAT-05)

Animación de inicio de la app del teléfono, hecha con [HyperFrames](https://github.com/heygen-com/hyperframes) (HTML + GSAP → MP4).

| Archivo | Qué es |
|---|---|
| `index.html` | La animación (2,9 s, 1080×1080, fondo `#0F0F1A`). |
| `assets/logo.png` | Logo recortado (sale de `generar_assets.py`). |
| `fonts/` | Orbitron y Rajdhani, las mismas fuentes de la app (licencia OFL incluida). |
| `vendor/gsap.min.js` | GSAP local, para que el render no dependa de internet. |
| `render.mjs` | Renderiza con el FFmpeg instalado por npm (no hace falta instalarlo en Windows). |
| `generar_assets.py` | Logo cuadrado para el splash nativo y los iconos de la app. |

## Uso

```powershell
cd branding/splash
npm install
npm run snapshot   # fotogramas clave en snapshots/ para revisar sin renderizar
npm run render     # deja el MP4 en mi_control_remoto/assets/splash/splash.mp4
npm run preview    # estudio de HyperFrames en el navegador
```

## Regla para no romper la transición

El **primer fotograma** del video es igual al splash nativo de Android: el logo centrado al **52 %** del ancho del cuadro, sobre `#0F0F1A`. En el teléfono, `SplashAnimado` (`lib/widgets/splash_animado.dart`) dibuja el video en un cuadro de 288 dp, el mismo tamaño que el icono del splash nativo (imagen de 1152 px). Si cambias el tamaño del logo:

1. Cambia `--logo-w` / `--logo-h` en `index.html` y `FRACCION` en `generar_assets.py`.
2. `python branding/splash/generar_assets.py`
3. En `mi_control_remoto`: `dart run flutter_native_splash:create` y `dart run flutter_launcher_icons`.
4. `npm run render`.

## Secuencia

1. 0,0–0,4 s · El logo se carga (se encoge un poco y empieza a brillar).
2. 0,4 s · Pulso: rebote, destello, dos ondas y chispas.
3. 0,5–1,1 s · Barrido de luz sobre el logo.
4. 0,8–1,4 s · El logo sube.
5. 1,0–1,7 s · Ecualizador que rebota y se aplasta en una línea de luz.
6. 1,7–2,3 s · «PLAYAUDIO» letra a letra y el lema «TU MÚSICA · TU JUEGO».
7. Final: el logo respira. La app funde el splash con un leve acercamiento; tocar la pantalla lo salta.
