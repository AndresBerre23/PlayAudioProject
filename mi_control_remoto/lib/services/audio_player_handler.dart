import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'dart:io' as io;
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import '../models/track_info.dart';

// ---------------------------------------------------------------------------
// FUENTE DE AUDIO DE YOUTUBE CON REINTENTOS LIMITADOS
// ---------------------------------------------------------------------------
// just_audio pide rangos de bytes a esta fuente. Si la conexión con googlevideo
// se corta a mitad de un rango, se vuelve a pedir desde el byte donde quedó,
// para entregar exactamente los bytes prometidos en Content-Length.
//
// Los reintentos tienen límite: tras [_maxFallosSeguidos] intentos seguidos sin
// avanzar, el stream termina con error y just_audio lo informa como fallo de
// reproducción, en lugar de reintentar para siempre (gasto de batería y
// bloqueos 429 de YouTube).
class UncrashableYtStreamAudioSource extends StreamAudioSource {
  final String videoId;
  final YoutubeExplode yt;

  static const String _userAgent =
      'com.google.android.youtube/20.10.38 (Linux; U; Android 11) gzip';
  static const int _maxFallosSeguidos = 5;
  static const int _maxRedirecciones = 5;

  // Se reutiliza entre peticiones de rango (cada seek es una petición nueva)
  // para no pedirle el manifest a YouTube una y otra vez.
  Future<AudioOnlyStreamInfo>? _streamInfo;
  int? _itagElegido;

  UncrashableYtStreamAudioSource(this.videoId, this.yt)
      : super(tag: 'UncrashableYtStream_$videoId');

  @override
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    final info = await _obtenerStreamInfo();
    final totalBytes = info.size.totalBytes;
    final inicio = (start ?? 0).clamp(0, totalBytes);
    // just_audio pasa [end] como posición EXCLUSIVA.
    final finExclusivo = (end ?? totalBytes).clamp(inicio, totalBytes);

    return StreamAudioResponse(
      sourceLength: totalBytes,
      contentLength: finExclusivo - inicio,
      offset: inicio,
      stream: _resilientStream(inicio, finExclusivo - 1),
      contentType: 'audio/mp4',
    );
  }

  Future<AudioOnlyStreamInfo> _obtenerStreamInfo() =>
      _streamInfo ??= _cargarStreamInfo();

  Future<AudioOnlyStreamInfo> _cargarStreamInfo() async {
    try {
      final manifest = await yt.videos.streamsClient.getManifest(videoId);
      final mp4 =
          manifest.audioOnly.where((s) => s.container.name == 'mp4').toList();
      if (mp4.isEmpty) {
        throw Exception('El video $videoId no tiene audio mp4');
      }
      // Preferir la pista original: en videos con doblaje automático hay varias
      // pistas de audio y la de más bitrate puede ser de otro idioma.
      final originales = mp4
          .where((s) => s.audioTrack == null || s.audioTrack!.audioIsDefault)
          .toList();
      final candidatos = originales.isNotEmpty ? originales : mp4;
      // Al renovar la URL (tras un 403) mantener el mismo formato, porque el
      // tamaño total ya se le informó a just_audio.
      final mismoFormato = candidatos.where((s) => s.tag == _itagElegido);
      final elegido = mismoFormato.isNotEmpty
          ? mismoFormato.first
          : candidatos.sortByBitrate().first;
      _itagElegido = elegido.tag;
      return elegido;
    } catch (_) {
      _streamInfo = null; // permitir pedirlo de nuevo en el próximo intento
      rethrow;
    }
  }

  Stream<List<int>> _resilientStream(int inicio, int finInclusivo) async* {
    var actual = inicio;
    var fallosSeguidos = 0;

    while (actual <= finInclusivo) {
      final antes = actual;
      final client = io.HttpClient();
      Object? fallo;
      try {
        final info = await _obtenerStreamInfo();
        final response =
            await _pedirRango(client, info.url, actual, finInclusivo);
        final status = response.statusCode;

        if (status == 416) {
          // El rango pedido ya está fuera del archivo: no quedan bytes.
          await response.drain<void>();
          break;
        }
        if (status == 403 || status == 404) {
          // URL caducada o firma inválida: pedir un manifest nuevo.
          await response.drain<void>();
          _streamInfo = null;
          throw io.HttpException('HTTP $status');
        }
        if (status != 206 && !(status == 200 && actual == 0)) {
          // Un 200 a mitad del archivo traería los bytes desde el principio.
          await response.drain<void>();
          throw io.HttpException('HTTP $status');
        }

        await for (final chunk in response) {
          final restantes = finInclusivo - actual + 1;
          if (chunk.length >= restantes) {
            yield chunk.length == restantes ? chunk : chunk.sublist(0, restantes);
            actual += restantes;
            break;
          }
          yield chunk;
          actual += chunk.length;
        }
        if (actual == antes) fallo = 'respuesta vacía';
      } catch (e) {
        fallo = e;
      } finally {
        client.close(force: true);
      }

      if (actual > antes) fallosSeguidos = 0;
      if (fallo != null && actual <= finInclusivo) {
        fallosSeguidos++;
        if (fallosSeguidos >= _maxFallosSeguidos) {
          debugPrint('[YtStream] $videoId: $fallosSeguidos fallos seguidos en '
              'el byte $actual ($fallo). Se abandona.');
          throw Exception('No se pudo descargar el audio de $videoId: $fallo');
        }
        final espera = Duration(seconds: 1 << (fallosSeguidos - 1)); // 1, 2, 4, 8 s
        debugPrint('[YtStream] $videoId: fallo en el byte $actual ($fallo). '
            'Reintento $fallosSeguidos de ${_maxFallosSeguidos - 1} '
            'en ${espera.inSeconds} s');
        await Future<void>.delayed(espera);
      }
    }
  }

  // Redirecciones a mano: dart:io pierde el User-Agent al seguir un 302 y
  // googlevideo responde 403 sin él.
  Future<io.HttpClientResponse> _pedirRango(
      io.HttpClient client, Uri url, int desde, int hasta) async {
    var destino = url;
    for (var i = 0;; i++) {
      final request = await client.getUrl(destino);
      request.followRedirects = false;
      request.headers.set(io.HttpHeaders.rangeHeader, 'bytes=$desde-$hasta');
      request.headers.set(io.HttpHeaders.userAgentHeader, _userAgent);
      final response = await request.close();
      final location = response.headers.value(io.HttpHeaders.locationHeader);
      if (!response.isRedirect || location == null || i >= _maxRedirecciones) {
        return response;
      }
      await response.drain<void>();
      destino = destino.resolve(location);
    }
  }
}

// ---------------------------------------------------------------------------
// AUDIO PLAYER HANDLER
// ---------------------------------------------------------------------------
class AudioPlayerHandler extends BaseAudioHandler with SeekHandler {
  final AudioPlayer _player = AudioPlayer(
  userAgent: 'com.google.android.youtube/20.10.38 (Linux; U; Android 11) gzip',
  useProxyForRequestHeaders: true, // CRÍTICO: Usa servidor proxy interno para lidiar con el 403.
  audioLoadConfiguration: AudioLoadConfiguration(
    androidLoadControl: AndroidLoadControl(
      minBufferDuration: const Duration(seconds: 10),
      maxBufferDuration: const Duration(seconds: 30),
      prioritizeTimeOverSizeThresholds: true,
    ),
  ),
);
  final YoutubeExplode _yt = YoutubeExplode();

  TrackInfo? _currentTrack;

  // Estado de preparación silenciosa
  // El player carga el StreamAudioSource en pausa mientras el WebView reproduce,
  // para que el handoff sea instantáneo cuando la app se minimice.
  bool _isPrepared = false;
  String? _preparedVideoId;

  Function()? _onNextCallback;
  Function()? _onPreviousCallback;
  Function()? _onStopCallback;

  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;
  bool get isPlaying => _player.playing;
  Duration get position => _player.position;
  Duration? get duration => _player.duration;
  TrackInfo? get currentTrack => _currentTrack;
  bool get isPrepared => _isPrepared;
  String? get preparedVideoId => _preparedVideoId;

  AudioPlayerHandler() {
    _init();
  }

  void _init() {
    _player.playbackEventStream.listen(
      _broadcastState,
      onError: (Object e, StackTrace st) {
        debugPrint('[Handler] Error en playbackEventStream: $e');
      },
    );

    _player.processingStateStream.listen((state) {
      if (state == ProcessingState.completed) {
        _onNextCallback?.call();
      }
    });
  }

  void _broadcastState(PlaybackEvent event) {
    final playing = _player.playing;

    final AudioProcessingState processingState;
    switch (_player.processingState) {
      case ProcessingState.idle:
        processingState = AudioProcessingState.idle;
      case ProcessingState.loading:
        processingState = AudioProcessingState.loading;
      case ProcessingState.buffering:
        processingState = AudioProcessingState.buffering;
      case ProcessingState.ready:
        processingState = AudioProcessingState.ready;
      case ProcessingState.completed:
        processingState = AudioProcessingState.completed;
    }

    playbackState.add(PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        if (playing) MediaControl.pause else MediaControl.play,
        MediaControl.skipToNext,
        MediaControl.stop,
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
      },
      androidCompactActionIndices: const [0, 1, 2],
      processingState: processingState,
      playing: playing,
      updatePosition: _player.position,
      bufferedPosition: _player.bufferedPosition,
      speed: _player.speed,
      queueIndex: event.currentIndex,
    ));
  }

  void setCallbacks({
    Function()? onNext,
    Function()? onPrevious,
    Function()? onStop,
  }) {
    _onNextCallback = onNext;
    _onPreviousCallback = onPrevious;
    _onStopCallback = onStop;
  }

  // ---------------------------------------------------------------------------
  // Overrides de BaseAudioHandler
  // ---------------------------------------------------------------------------

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() async {
    await _player.stop();
    _onStopCallback?.call();
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> skipToNext() async => _onNextCallback?.call();

  @override
  Future<void> skipToPrevious() async => _onPreviousCallback?.call();

  @override
  Future<void> onTaskRemoved() async {
    await _player.stop();
    await _player.dispose();
    _yt.close();
    await super.onTaskRemoved();
  }

  // ---------------------------------------------------------------------------
  // PASO 1 — Preparar el player en silencio mientras el WebView reproduce
  //
  // Se llama desde audio_provider sin await, 4 segundos después de que
  // arranca la canción. Carga el StreamAudioSource pero NO hace play.
  // El StreamAudioSource resuelve la URL internamente — nunca expira.
  // ---------------------------------------------------------------------------
  Future<void> prepareTrackSilently(TrackInfo track) async {
  if (_isPrepared && _preparedVideoId == track.videoId) return;

  debugPrint('[Handler] Preparando silenciosamente: ${track.videoId}');
  _currentTrack = track;

  mediaItem.add(MediaItem(
    id: track.videoId,
    title: track.title,
    artist: track.author,
    artUri: track.thumbnailUrl.isNotEmpty
        ? Uri.parse(track.thumbnailUrl)
        : null,
    duration: track.duration,
  ));

  try {
    // Ponemos volumen a 0 para que no interfiera con el WebView
    await _player.setVolume(0.0);
    // CRÍTICO: Enviamos nuestro Proxy indestructible
    await _player.setAudioSource(UncrashableYtStreamAudioSource(track.videoId, _yt));
    
    // CRÍTICO: En vez de simplemente prepararlo, lo iniciamos (play) a volumen 0.
    // Esto fuerza a Android a iniciar el Foreground Service INMEDIATAMENTE mientras 
    // la app aún está abierta, previniendo que los Sockets y Dart se congelen al minimizar.
    await _player.play();
    
    _isPrepared = true;
    _preparedVideoId = track.videoId;
    debugPrint('[Handler] ¡Listo! Player activo silenciosamente, previniendo cortes de Android.');
  } catch (e) {
    debugPrint('[Handler] Error preparando: $e');
    _isPrepared = false;
    _preparedVideoId = null;
  }
}

  // ---------------------------------------------------------------------------
  // PASO 2 — Handoff cuando la app se minimiza
  //
  // Si el player ya está preparado (caso normal), solo hace seek + play
  // lo cual es instantáneo y Android no puede interrumpirlo.
  // Si no está preparado (fallback), carga y reproduce desde cero.
  // ---------------------------------------------------------------------------
  Future<void> resumeOrPlayTrack(TrackInfo track, Duration startPosition) async {
  if (_isPrepared && _preparedVideoId == track.videoId) {
    debugPrint('[Handler] Handoff instantáneo desde estado ready.');
    _currentTrack = track;

    mediaItem.add(MediaItem(
      id: track.videoId,
      title: track.title,
      artist: track.author,
      artUri: track.thumbnailUrl.isNotEmpty
          ? Uri.parse(track.thumbnailUrl)
          : null,
      duration: track.duration,
    ));

    try {
      // Si por alguna razón volvió a loading, esperar
      if (_player.processingState == ProcessingState.loading ||
          _player.processingState == ProcessingState.buffering) {
        debugPrint('[Handler] Player en ${_player.processingState}, esperando ready...');
        await _player.processingStateStream
            .firstWhere((s) => s == ProcessingState.ready)
            .timeout(const Duration(seconds: 10));
      }
      await _player.seek(startPosition);
      await _player.setVolume(1.0); // Restaurar volumen
      if (!_player.playing) {
        await _player.play();
      }
      debugPrint('[Handler] ¡Handoff exitoso!');
    } catch (e) {
      debugPrint('[Handler] Error en handoff, intentando fallback: $e');
      // Si falla, intentar cargar desde cero
      await playTrack(track, track.videoId);
    } finally {
      _isPrepared = false;
      _preparedVideoId = null;
    }
  } else {
    debugPrint('[Handler] No preparado — cargando desde cero (fallback)...');
    await playTrack(track, track.videoId);
    try {
      await _player.seek(startPosition);
    } catch (e) {
      debugPrint('[Handler] Error en seek del fallback: $e');
    }
  }
}

  // ---------------------------------------------------------------------------
  // Modo sin video de fondo (videoFondoActivo = false)
  // Carga y reproduce directamente con el StreamProxy
  // ---------------------------------------------------------------------------
  Future<void> playTrack(TrackInfo track, String videoId) async {
    _currentTrack = track;
    _isPrepared = false;
    _preparedVideoId = null;

    mediaItem.add(MediaItem(
      id: track.videoId,
      title: track.title,
      artist: track.author,
      artUri: track.thumbnailUrl.isNotEmpty
          ? Uri.parse(track.thumbnailUrl)
          : null,
      duration: track.duration,
    ));

    try {
      await _player.setAudioSource(UncrashableYtStreamAudioSource(videoId, _yt));
      await _player.play();
      debugPrint('[Handler] playTrack: reproduciendo con Proxy Indestructible.');
    } catch (e) {
      debugPrint('[Handler] Error en playTrack: $e');
      rethrow;
    }
  }

  // ---------------------------------------------------------------------------
  // Utilidades
  // ---------------------------------------------------------------------------

  Future<void> setVolume(double volume) =>
      _player.setVolume(volume.clamp(0.0, 1.0));

  void invalidatePreload() {
    _isPrepared = false;
    _preparedVideoId = null;
    debugPrint('[Handler] Estado de preparación invalidado.');
  }

  void disposeHandler() {
    _player.dispose();
    _yt.close();
  }
}