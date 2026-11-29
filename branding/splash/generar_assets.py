"""Genera las imágenes del logo para el splash y los iconos (FEAT-05).

Uso (desde la carpeta del proyecto):  python branding/splash/generar_assets.py

Salidas:
- branding/splash/assets/logo.png          logo recortado que usa la animación
- mi_control_remoto/assets/splash/splash_logo.png   splash nativo (1152 px)
- mi_control_remoto/assets/splash/icono_frente.png  icono adaptativo (frente)
- mi_control_remoto/assets/splash/icono_app.png     icono clásico e iOS

Después: `dart run flutter_native_splash:create` y `dart run flutter_launcher_icons`
dentro de mi_control_remoto.

Importante: FRACCION tiene que coincidir con el ancho del logo en el primer
fotograma de index.html (--logo-w: 52 % de 1080 px). Si no, el paso del splash
nativo al animado da un salto.
"""
import os

from PIL import Image

RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FONDO = (0x0F, 0x0F, 0x1A, 255)
# Android 12 recorta el icono del splash fuera de un círculo de 2/3 del cuadro:
# el logo (3:2) cabe entero con un 52 % del ancho.
FRACCION = 0.52

src = Image.open(os.path.join(RAIZ, 'mi_control_remoto', 'assets', 'LogoSinTexto.PNG')).convert('RGBA')
logo = src.crop(src.split()[3].getbbox())


def centrado(lado, fraccion, fondo=(0, 0, 0, 0)):
    lienzo = Image.new('RGBA', (lado, lado), fondo)
    w = round(lado * fraccion)
    h = round(w * logo.height / logo.width)
    lienzo.alpha_composite(logo.resize((w, h), Image.LANCZOS), ((lado - w) // 2, (lado - h) // 2))
    return lienzo


destino = os.path.join(RAIZ, 'mi_control_remoto', 'assets', 'splash')
os.makedirs(destino, exist_ok=True)
logo.save(os.path.join(RAIZ, 'branding', 'splash', 'assets', 'logo.png'))
centrado(1152, FRACCION).save(os.path.join(destino, 'splash_logo.png'))
centrado(1024, 0.60).save(os.path.join(destino, 'icono_frente.png'))  # zona segura del icono adaptativo
centrado(1024, 0.80, FONDO).save(os.path.join(destino, 'icono_app.png'))
print('Listo:', logo.size)
