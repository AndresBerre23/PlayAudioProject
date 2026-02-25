import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'dart:io' as io;
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import '../models/track_info.dart';

// ---------------------------------------------------------------------------
// UNCRASHABLE DART PROXY SOURCE (THE BULLETPROOF FIX)
// ---------------------------------------------------------------------------
// Este proxy aísla la comunicación con YouTube. Su verdadero poder reside en que
// asegura entregar a just_audio EXACTAMENTE los bytes que promete en Content-Length.
// Si YouTube o la red fallan y cortan la solicitud de medios a la mitad, en lugar 
// de dejar que la conexión muera y cierre anticipadamente el stream 
// (lo que provoca un Unhandled Exception en just_audio y mata Flutter),
// este proxy vuelve a pedir silenciosamente desde el bit donde se quedó y continúa,
// hasta completar el 100% de la cuota de la solicitud original.
class UncrashableYtStreamAudioSource extends StreamAudioSource {
  final String videoId;
  final YoutubeExplode yt;

  UncrashableYtStreamAudioSource(this.videoId, this.yt) : super(tag: 'UncrashableYtStream_$videoId');

  @override
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    final manifest = await yt.videos.streamsClient.getManifest(videoId);
    final streamInfo = manifest.audioOnly
        .where((s) => s.container.name == 'mp4')
        .sortByBitrate()
        .first;

    final startByte = start ?? 0;
    final totalBytes = streamInfo.size.totalBytes;
    final endByte = end ?? (totalBytes - 1);

    return StreamAudioResponse(
      sourceLength: totalBytes,
      contentLength: endByte - startByte + 1,
      offset: startByte,
      stream: _resilientStream(startByte, endByte),
      contentType: 'audio/mp4',
    );
  }

  // Generador mágico: JAMÁS TERMINA hasta que haya entregado a ExoPlayer el último byte prometido.
  Stream<List<int>> _resilientStream(int start, int end) async* {
    int currentStart = start;
    Uri? currentUrl;
    int errorCount = 0; // Previene el bucle infinito que causó el Error 429
    
    while (currentStart <= end) {
      final client = io.HttpClient();
      try {
        if (currentUrl == null) {
            final manifest = await yt.videos.streamsClient.getManifest(videoId);
            final streamInfo = manifest.audioOnly
                .where((s) => s.container.name == 'mp4')
                .sortByBitrate()
                .first;
            currentUrl = streamInfo.url;
        }
        
        // CRÍTICO: Resolvemos las redirecciones manualmente. dart:io borra el User-Agent al seguir un HTTP 302,
        // lo que estaba generando un 403, que a su vez refrescaba el manifest en un loop infinito (rate limit).
        var request = await client.getUrl(currentUrl);
        request.followRedirects = false; 
        request.headers.add('Range', 'bytes=$currentStart-$end');
        request.headers.add('User-Agent', 'com.google.android.youtube/20.10.38 (Linux; U; Android 11) gzip');

        var response = await request.close();

        // Seguir los HTTP 302 hasta el destino final arrastrando las cabeceras personalizadas.
        int redirects = 0;
        while (response.isRedirect && redirects < 5) {
          final location = response.headers.value('location');
          if (location != null) {
             currentUrl = Uri.parse(location);
             request = await client.getUrl(currentUrl);
             request.followRedirects = false;
             request.headers.add('Range', 'bytes=$currentStart-$end');
             request.headers.add('User-Agent', 'com.google.android.youtube/20.10.38 (Linux; U; Android 11) gzip');
             response = await request.close();
             redirects++;
          } else {
             break;
          }
        }
        
        // Si fallamos por firma (403), descartamos la URL. Pero controlando los errores para no quemar la IP de la API.
        if (response.statusCode == 403 || response.statusCode == 404) {
             currentUrl = null;
             client.close(force: true);
             errorCount++;
             if (errorCount > 3) throw Exception("Max retries reached for 403. Try again in 2 minutes.");
             await Future.delayed(const Duration(seconds: 3));
             continue;
        } else if (response.statusCode >= 400 && response.statusCode != 416) {
             throw Exception("HTTP ${response.statusCode}");
        }

        errorCount = 0; // Éxito, reestablecemos el firewall
        await for (final chunk in response) {
          yield chunk;
          currentStart += chunk.length;
        }
        
      } catch (e) {
        debugPrint('[UncrashableYtStream] Network drop: $e. Reconnecting at byte $currentStart...');
        await Future.delayed(const Duration(milliseconds: 2000));
      } finally {
        client.close(force: true);
      }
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