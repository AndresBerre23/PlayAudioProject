import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:video_player/video_player.dart';

/// Video del splash. Se crea y empieza a cargar al principio de `main()`, en
/// paralelo con el resto del arranque: así está listo antes.
class VideoSplash {
  static const String _asset = 'assets/splash/splash.mp4';

  static VideoPlayerController? _controlador;
  static Future<void>? _carga;

  static void precargar() {
    if (_controlador != null) return;
    final c = VideoPlayerController.asset(
      _asset,
      // Sin pedir el foco de audio: no debe pausar la música de otras apps
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    _controlador = c;
    _carga = c.initialize().then((_) => c.setVolume(0));
  }

  static (VideoPlayerController, Future<void>) tomar() {
    precargar();
    return (_controlador!, _carga!);
  }
}

/// Splash animado (FEAT-05). Se dibuja encima de toda la app mientras esta
/// arranca por debajo, y se retira solo al terminar el video.
///
/// Cómo se une con el splash nativo sin que se note:
/// - `main()` mantiene el splash nativo ([FlutterNativeSplash.preserve]).
/// - En cuanto Flutter pinta, este widget muestra una **portada**: la misma
///   imagen del splash nativo (`splash_logo.png`, el logo al 52 % de un cuadro
///   de [_ladoDp] dp), en el mismo sitio. Entonces se quita el splash nativo:
///   su fundido de salida (Android 12+) pasa sobre una imagen idéntica.
/// - El primer fotograma del video es esa misma imagen. Cuando el video ya
///   avanza, la portada desaparece y queda la animación.
/// - Los bordes del video se funden con el fondo: el color decodificado del MP4
///   puede variar un punto respecto a [fondoSplash].
///
/// El video se hace en `branding/splash` con HyperFrames (`npm run render`).
class SplashAnimado extends StatefulWidget {
  const SplashAnimado({super.key});

  /// Fondo del splash nativo y del video.
  static const Color fondoSplash = Color(0xFF0F0F1A);

  @override
  State<SplashAnimado> createState() => _SplashAnimadoState();
}

class _SplashAnimadoState extends State<SplashAnimado> {
  /// Lado del icono del splash nativo de Android (imagen de 1152 px = 288 dp).
  static const double _ladoDp = 288;
  static const AssetImage _portada = AssetImage('assets/splash/splash_logo.png');

  /// Límite para cargar el video: si no carga, la app nunca queda tapada.
  static const Duration _limiteCarga = Duration(seconds: 5);
  static const Duration _salida = Duration(milliseconds: 420);

  /// La portada se quita cuando el video ya lleva este tiempo: sus primeros
  /// fotogramas son casi iguales al logo quieto, así el cambio no se ve.
  static const Duration _videoEstable = Duration(milliseconds: 90);

  VideoPlayerController? _video;
  bool _videoListo = false;
  bool _mostrarPortada = true;
  bool _saliendo = false;
  bool _terminado = false;
  bool _nativoQuitado = false;
  bool _arrancado = false;
  Timer? _timerLimite;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_arrancado) return;
    _arrancado = true;
    _timerLimite = Timer(_limiteCarga, _terminar);
    _mostrarPortadaYQuitarNativo();
    _iniciarVideo();
  }

  /// La portada decodificada y en pantalla -> fuera el splash nativo.
  Future<void> _mostrarPortadaYQuitarNativo() async {
    try {
      await precacheImage(_portada, context);
    } catch (_) {}
    if (!mounted) return;
    setState(() {}); // pinta la portada ya decodificada
    await _esperarFotogramas(2);
    _quitarNativo();
  }

  Future<void> _iniciarVideo() async {
    final (video, carga) = VideoSplash.tomar();
    _video = video;
    try {
      await carga;
      if (!mounted || _saliendo) return;
      video.addListener(_alAvanzarVideo);
      setState(() => _videoListo = true);
      // Espera a que el splash nativo ya no esté, para no perder el comienzo
      while (!_nativoQuitado && mounted) {
        await _esperarFotogramas(1);
      }
      await _esperarFotogramas(2);
      if (!mounted || _saliendo) return;
      // El límite pasa a ser lo que dura el video (más un margen), para no
      // cortar la animación en un teléfono lento
      _timerLimite?.cancel();
      _timerLimite = Timer(video.value.duration + const Duration(seconds: 1), _terminar);
      await video.play();
    } catch (e) {
      debugPrint('[Splash] No se pudo reproducir el video: $e');
      _terminar();
    }
  }

  Future<void> _esperarFotogramas(int n) async {
    for (var i = 0; i < n; i++) {
      final listo = Completer<void>();
      WidgetsBinding.instance.addPostFrameCallback((_) => listo.complete());
      WidgetsBinding.instance.scheduleFrame();
      await listo.future;
    }
  }

  void _alAvanzarVideo() {
    final video = _video;
    if (video == null || !mounted) return;
    final valor = video.value;
    if (_mostrarPortada && valor.position >= _videoEstable) {
      setState(() => _mostrarPortada = false);
    }
    final fin = valor.duration;
    if (fin > Duration.zero && valor.position >= fin - const Duration(milliseconds: 60)) {
      _terminar();
    }
    if (valor.hasError) _terminar();
  }

  void _quitarNativo() {
    if (_nativoQuitado) return;
    _nativoQuitado = true;
    FlutterNativeSplash.remove();
  }

  /// Funde el splash y lo retira. También al tocar la pantalla.
  void _terminar() {
    _timerLimite?.cancel();
    _quitarNativo();
    if (_saliendo || !mounted) return;
    setState(() => _saliendo = true);
    Future.delayed(_salida, () {
      if (!mounted) return;
      _soltarVideo();
      setState(() => _terminado = true);
    });
  }

  void _soltarVideo() {
    _video?.removeListener(_alAvanzarVideo);
    _video?.dispose();
    _video = null;
  }

  @override
  void dispose() {
    _timerLimite?.cancel();
    _soltarVideo();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_terminado) return const SizedBox.shrink();
    final video = _video;
    return AnimatedOpacity(
      opacity: _saliendo ? 0 : 1,
      duration: _salida,
      curve: Curves.easeOutCubic,
      child: AnimatedScale(
        // Al salir, un leve acercamiento: se siente como entrar en la app
        scale: _saliendo ? 1.06 : 1,
        duration: _salida,
        curve: Curves.easeOutCubic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _terminar, // tocar para saltarlo
          child: ColoredBox(
            color: SplashAnimado.fondoSplash,
            child: Center(
              child: SizedBox.square(
                dimension: _ladoDp,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (video != null && _videoListo)
                      ShaderMask(
                        // Funde los bordes del video con el fondo
                        blendMode: BlendMode.dstIn,
                        shaderCallback: (rect) => const RadialGradient(
                          radius: 0.5,
                          colors: [Colors.white, Colors.white, Colors.transparent],
                          stops: [0, 0.86, 1],
                        ).createShader(rect),
                        child: VideoPlayer(video),
                      ),
                    if (_mostrarPortada)
                      const Image(image: _portada, fit: BoxFit.fill, filterQuality: FilterQuality.medium),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
