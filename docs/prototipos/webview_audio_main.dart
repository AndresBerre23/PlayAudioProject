// Prototipo: ¿el reproductor oficial de YouTube (IFrame API dentro de un
// WebView) sigue sonando con la app en segundo plano, si hay un servicio de
// audio en primer plano?
//
// Arranca solo el video VIDEO y escribe en logcat cada 5 s:
//   [PROTO] estado=<estado YT> t=<segundo actual> ...
// Estados YT: -1 sin empezar, 0 terminado, 1 sonando, 2 pausado, 3 cargando.
import 'dart:async';
import 'dart:collection';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

const videoId = String.fromEnvironment('VIDEO', defaultValue: 'HJ9Mzq_wYSc');

late final WebViewAudioHandler handler;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  handler = await AudioService.init(
    builder: () => WebViewAudioHandler(),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.claude.prueba.audio',
      androidNotificationChannelName: 'Prueba audio',
      // Como la app real: el servicio sigue en primer plano aunque se pause,
      // para que al reanudar desde segundo plano Android no silencie el audio.
      androidNotificationOngoing: false,
      androidStopForegroundOnPause: false,
    ),
  );
  Timer.periodic(const Duration(seconds: 5), (_) {
    debugPrint('[PROTO] estado=${handler.estado} '
        't=${handler.tiempo.toStringAsFixed(1)} de ${handler.duracion.toStringAsFixed(0)} '
        'reportes=${handler.reportes}');
  });
  runApp(const App());
}

/// Servicio de audio cuyo "motor" es el reproductor de YouTube del WebView.
class WebViewAudioHandler extends BaseAudioHandler {
  InAppWebViewController? controller;
  int estado = -1;
  double tiempo = 0;
  double duracion = 0;
  int reportes = 0;

  WebViewAudioHandler() {
    mediaItem.add(const MediaItem(id: videoId, title: 'Prueba WebView', artist: videoId));
  }

  void actualizar(int nuevoEstado, double t, double d) {
    reportes++;
    final cambio = nuevoEstado != estado;
    estado = nuevoEstado;
    tiempo = t;
    duracion = d;
    if (!cambio) return;
    // 3 = cargando: sigue contando como "sonando" para no soltar el servicio.
    final sonando = nuevoEstado == 1 || (nuevoEstado == 3 && playbackState.value.playing);
    debugPrint('[PROTO] cambio de estado -> $nuevoEstado (playing=$sonando)');
    playbackState.add(PlaybackState(
      controls: [sonando ? MediaControl.pause : MediaControl.play],
      processingState: nuevoEstado == 3
          ? AudioProcessingState.buffering
          : nuevoEstado == 0
              ? AudioProcessingState.completed
              : AudioProcessingState.ready,
      playing: sonando,
      updatePosition: Duration(milliseconds: (t * 1000).round()),
    ));
  }

  @override
  Future<void> play() async {
    await controller?.evaluateJavascript(source: 'player.playVideo()');
  }

  @override
  Future<void> pause() async {
    await controller?.evaluateJavascript(source: 'player.pauseVideo()');
  }
}

// Para que YouTube no se pause al ocultarse la página: la página y el iframe
// siempre se ven como visibles.
const _scriptVisibilidad = '''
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

const _html = '''
<!DOCTYPE html>
<html>
<head><meta name="viewport" content="width=device-width, initial-scale=1"></head>
<body style="margin:0;background:#000">
<div id="player"></div>
<script>
  var tag = document.createElement('script');
  tag.src = 'https://www.youtube.com/iframe_api';
  document.head.appendChild(tag);
  var player;
  function onYouTubeIframeAPIReady() {
    player = new YT.Player('player', {
      width: '100%', height: '100%', videoId: '$videoId',
      playerVars: { autoplay: 1, playsinline: 1, controls: 0, enablejsapi: 1, rel: 0, fs: 0 },
      events: {
        onReady: function (e) { e.target.playVideo(); reportar(); },
        onStateChange: function () { reportar(); },
        onError: function (e) { window.flutter_inappwebview.callHandler('error', e.data); }
      }
    });
  }
  function reportar() {
    if (!player || !player.getPlayerState) return;
    window.flutter_inappwebview.callHandler('estado',
      player.getPlayerState(), player.getCurrentTime(), player.getDuration());
  }
  setInterval(reportar, 1000);
</script>
</body>
</html>
''';

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Prueba: YouTube en WebView con la app en segundo plano',
                    style: TextStyle(color: Colors.white)),
              ),
              SizedBox(
                width: 320,
                height: 180,
                child: InAppWebView(
                  initialData: InAppWebViewInitialData(
                    data: _html,
                    baseUrl: WebUri.uri(Uri.https('youtube-nocookie.com')),
                    mimeType: 'text/html',
                    encoding: 'utf-8',
                  ),
                  initialUserScripts: UnmodifiableListView([
                    UserScript(
                      source: _scriptVisibilidad,
                      injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
                      forMainFrameOnly: false,
                    ),
                  ]),
                  initialSettings: InAppWebViewSettings(
                    mediaPlaybackRequiresUserGesture: false,
                    allowsInlineMediaPlayback: true,
                    allowBackgroundAudioPlaying: true,
                    javaScriptEnabled: true,
                    // Igual que youtube_player_flutter con forceHD (como la app)
                    userAgent: 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_14_6) AppleWebKit/537.36 '
                        '(KHTML, like Gecko) Chrome/77.0.3865.90 Safari/537.36',
                  ),
                  onWebViewCreated: (controller) {
                    handler.controller = controller;
                    controller.addJavaScriptHandler(
                      handlerName: 'estado',
                      callback: (args) {
                        handler.actualizar((args[0] as num).toInt(),
                            (args[1] as num).toDouble(), (args[2] as num).toDouble());
                      },
                    );
                    controller.addJavaScriptHandler(
                      handlerName: 'error',
                      callback: (args) => debugPrint('[PROTO] error del reproductor: $args'),
                    );
                  },
                  onConsoleMessage: (_, m) => debugPrint('[PROTO] consola: ${m.message}'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
