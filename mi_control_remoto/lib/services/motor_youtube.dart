import 'dart:async';
import 'dart:collection';

import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// Estados de la IFrame API de YouTube.
class EstadoYoutube {
  static const sinEmpezar = -1;
  static const terminado = 0;
  static const sonando = 1;
  static const pausado = 2;
  static const cargando = 3;
  static const enCola = 5;
}

/// Lo que informa el reproductor cada segundo y en cada cambio de estado.
class EstadoMotor {
  final int estado;
  final double tiempo;
  final double duracion;
  final String videoId;

  const EstadoMotor(this.estado, this.tiempo, this.duracion, this.videoId);
}

/// Motor de audio del modo local: el reproductor oficial de YouTube (IFrame API)
/// dentro de un WebView que vive en la raíz de la app ([CapaMotorYoutube]).
///
/// Se eligió este motor porque YouTube bloquea (403) la descarga directa del
/// audio de muchos videoclips (ver docs/DECISION_MOTOR_AUDIO.md). Con
/// `allowBackgroundAudioPlaying` y el servicio en primer plano de
/// `audio_service`, el WebView sigue sonando con la app minimizada.
class MotorYoutube {
  InAppWebViewController? _controller;
  bool _paginaLista = false;

  /// Último pedido de carga hecho antes de que la página estuviera lista.
  String? _cargaPendiente;
  double _inicioPendiente = 0;

  final _estados = StreamController<EstadoMotor>.broadcast();
  final _errores = StreamController<(int codigo, String videoId)>.broadcast();

  /// Si el video se ve a pantalla completa detrás del reproductor expandido.
  final ValueNotifier<bool> mostrarVideo = ValueNotifier(false);

  Stream<EstadoMotor> get estados => _estados.stream;
  Stream<(int codigo, String videoId)> get errores => _errores.stream;

  /// Carga [videoId] y empieza a reproducirlo desde [inicio] segundos.
  Future<void> cargar(String videoId, {double inicio = 0}) async {
    if (!_paginaLista || _controller == null) {
      _cargaPendiente = videoId;
      _inicioPendiente = inicio;
      return;
    }
    await _js("cargar('${_escapar(videoId)}', $inicio)");
  }

  Future<void> reproducir() => _js('reproducir()');
  Future<void> pausar() => _js('pausar()');
  Future<void> irA(double segundos) => _js('irA($segundos)');

  /// Volumen del reproductor, de 0 a 100.
  Future<void> volumen(int valor) => _js('volumen(${valor.clamp(0, 100)})');

  Future<void> _js(String codigo) async {
    if (!_paginaLista || _controller == null) return;
    try {
      await _controller!.evaluateJavascript(source: codigo);
    } catch (e) {
      debugPrint('[Motor] Error ejecutando "$codigo": $e');
    }
  }

  String _escapar(String texto) =>
      texto.replaceAll(RegExp(r"[^A-Za-z0-9_-]"), '');

  void _conectar(InAppWebViewController controller) {
    debugPrint('[Motor] WebView creado');
    _controller = controller;
    controller.addJavaScriptHandler(
      handlerName: 'lista',
      callback: (_) {
        _paginaLista = true;
        debugPrint('[Motor] Reproductor de YouTube listo');
        final pendiente = _cargaPendiente;
        _cargaPendiente = null;
        if (pendiente != null) cargar(pendiente, inicio: _inicioPendiente);
      },
    );
    controller.addJavaScriptHandler(
      handlerName: 'estado',
      callback: (args) {
        _estados.add(
          EstadoMotor(
            (args[0] as num).toInt(),
            (args[1] as num).toDouble(),
            (args[2] as num).toDouble(),
            args[3] as String? ?? '',
          ),
        );
      },
    );
    controller.addJavaScriptHandler(
      handlerName: 'error',
      callback: (args) {
        final codigo = (args[0] as num).toInt();
        final videoId = args[1] as String? ?? '';
        debugPrint('[Motor] Error del reproductor $codigo con $videoId');
        _errores.add((codigo, videoId));
      },
    );
  }

  // Para que YouTube no se pause cuando Android oculta la página: la página y
  // el iframe del reproductor siempre se ven como visibles.
  static const _scriptVisibilidad = '''
(function () {
  try {
    Object.defineProperty(document, 'hidden', { get: function () { return false; }, configurable: true });
    Object.defineProperty(document, 'visibilityState', { get: function () { return 'visible'; }, configurable: true });
    Object.defineProperty(document, 'webkitVisibilityState', { get: function () { return 'visible'; }, configurable: true });
    document.addEventListener('visibilitychange', function (e) { e.stopImmediatePropagation(); }, true);
    window.addEventListener('pagehide', function (e) { e.stopImmediatePropagation(); }, true);
  } catch (e) {}
})();
''';

  // La página se arma igual que youtube_player_flutter (baseUrl youtube-nocookie,
  // sin `origin`): con otra combinación el reproductor responde con el error 152.
  static const _html = '''
<!DOCTYPE html>
<html>
<head><meta name="viewport" content="width=device-width, initial-scale=1"></head>
<body style="margin:0;background:#000;overflow:hidden">
<div id="player"></div>
<script>
  console.log('[motor] script de la pagina cargado');
  var tag = document.createElement('script');
  tag.src = 'https://www.youtube.com/iframe_api';
  document.head.appendChild(tag);

  var player = null;
  var idActual = '';

  // El puente con Flutter puede no estar listo cuando carga la API de YouTube:
  // los avisos se guardan hasta que lo esté.
  var puenteListo = false;
  var pendientes = [];
  function enviar(m) {
    window.flutter_inappwebview.callHandler.apply(window.flutter_inappwebview, m);
  }
  function marcarPuenteListo() {
    if (puenteListo) return;
    puenteListo = true;
    console.log('[motor] puente con Flutter listo');
    pendientes.forEach(enviar);
    pendientes = [];
  }
  window.addEventListener('flutterInAppWebViewPlatformReady', marcarPuenteListo);
  var revisarPuente = setInterval(function () {
    if (puenteListo) { clearInterval(revisarPuente); return; }
    if (window.flutter_inappwebview && window.flutter_inappwebview._platformReady) marcarPuenteListo();
  }, 500);
  function avisar() {
    var m = Array.prototype.slice.call(arguments);
    // Respaldo por si el evento se disparó antes de registrar el listener
    if (!puenteListo && window.flutter_inappwebview && window.flutter_inappwebview._platformReady) {
      marcarPuenteListo();
    }
    if (puenteListo) enviar(m); else pendientes.push(m);
  }

  function onYouTubeIframeAPIReady() {
    console.log('[motor] API de YouTube cargada');
    avisar('lista');
  }

  function cargar(id, inicio) {
    idActual = id;
    if (!player) {
      player = new YT.Player('player', {
        width: '100%', height: '100%', videoId: id,
        playerVars: { autoplay: 1, playsinline: 1, controls: 0, enablejsapi: 1, rel: 0, fs: 0,
                      iv_load_policy: 3, start: Math.floor(inicio || 0) },
        events: {
          onReady: function (e) { e.target.playVideo(); reportar(); },
          onStateChange: function () { reportar(); },
          onError: function (e) { avisar('error', e.data, idActual); }
        }
      });
    } else {
      player.loadVideoById({ videoId: id, startSeconds: inicio || 0 });
    }
  }

  function reproducir() { if (player && player.playVideo) player.playVideo(); }
  function pausar() { if (player && player.pauseVideo) player.pauseVideo(); }
  function irA(s) { if (player && player.seekTo) player.seekTo(s, true); }
  function volumen(v) { if (player && player.setVolume) player.setVolume(v); }

  function reportar() {
    if (!player || !player.getPlayerState) return;
    avisar('estado', player.getPlayerState(), player.getCurrentTime() || 0,
           player.getDuration() || 0, idActual);
  }
  setInterval(reportar, 1000);
</script>
</body>
</html>
''';
}

/// Capa con el WebView del [MotorYoutube]. Va en la raíz de la app (encima de
/// la navegación y debajo del reproductor global) y **nunca se quita del árbol**:
/// si se destruyera, la música se cortaría.
///
/// Con [MotorYoutube.mostrarVideo] en `false` se dibuja escalado a 1×1 px en la
/// esquina (invisible en la práctica); en `true` ocupa toda la pantalla como
/// fondo. No se usa opacidad 0: Flutter no pinta lo que tiene opacidad 0 y,
/// sin pintarse, el WebView nativo no llega a crearse.
class CapaMotorYoutube extends StatelessWidget {
  final MotorYoutube motor;

  const CapaMotorYoutube({super.key, required this.motor});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: motor.mostrarVideo,
      builder: (context, mostrar, child) {
        final pantalla = MediaQuery.sizeOf(context);
        return AnimatedPositioned(
          duration: const Duration(milliseconds: 300),
          left: 0,
          top: 0,
          width: mostrar ? pantalla.width : 1,
          height: mostrar ? pantalla.height : 1,
          child: child!,
        );
      },
      // Misma estructura siempre: cambiar el tamaño no recrea el WebView, que
      // internamente sigue midiendo 640×360 (lo que necesita YouTube).
      child: IgnorePointer(
        child: ClipRect(
          child: FittedBox(
            fit: BoxFit.cover,
            child: Transform.scale(
              scale: 1.3, // recorta los bordes con controles de YouTube
              child: SizedBox(
                width: 640,
                height: 360,
                child: InAppWebView(
                  initialData: InAppWebViewInitialData(
                    data: MotorYoutube._html,
                    baseUrl: WebUri.uri(Uri.https('youtube-nocookie.com')),
                    mimeType: 'text/html',
                    encoding: 'utf-8',
                  ),
                  initialUserScripts: UnmodifiableListView([
                    UserScript(
                      source: MotorYoutube._scriptVisibilidad,
                      injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
                      forMainFrameOnly: false,
                    ),
                  ]),
                  initialSettings: InAppWebViewSettings(
                    mediaPlaybackRequiresUserGesture: false,
                    allowsInlineMediaPlayback: true,
                    // Sin esto Android pausa el audio del WebView al salir de la app
                    allowBackgroundAudioPlaying: true,
                    javaScriptEnabled: true,
                    transparentBackground: true,
                    disableContextMenu: true,
                    supportZoom: false,
                    // Igual que youtube_player_flutter con forceHD
                    userAgent:
                        'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_14_6) '
                        'AppleWebKit/537.36 (KHTML, like Gecko) Chrome/77.0.3865.90 Safari/537.36',
                  ),
                  onWebViewCreated: motor._conectar,
                  onLoadStop: (_, url) => debugPrint('[Motor] Pagina cargada: $url'),
                  onReceivedError: (_, req, err) =>
                      debugPrint('[Motor] Error de carga ${req.url}: ${err.description}'),
                  onConsoleMessage: (_, m) {
                    debugPrint('[Motor] consola: ${m.message}');
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
