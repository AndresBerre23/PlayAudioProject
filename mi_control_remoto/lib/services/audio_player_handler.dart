import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import '../models/track_info.dart';

// ---------------------------------------------------------------------------
// STREAMING PROXY
// Resuelve la URL internamente cada vez que ExoPlayer la necesita.
// Nunca guardamos URLs firmadas — así evitamos el error 403.
// ---------------------------------------------------------------------------
class YtStreamAudioSource extends StreamAudioSource {
  final String videoId;
  final YoutubeExplode yt;

  YtStreamAudioSource(this.videoId, this.yt) : super(tag: 'YtStream_$videoId');

  @override
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    final manifest = await yt.videos.streamsClient.getManifest(videoId);

    final streamInfo = manifest.audioOnly
        .where((s) => s.container.name == 'mp4')
        .sortByBitrate()
        .first;

    final totalBytes = streamInfo.size.totalBytes;
    final startByte = start ?? 0;
    final endByte = end ?? totalBytes;

    final stream = yt.videos.streamsClient.get(streamInfo);

    return StreamAudioResponse(
      sourceLength: totalBytes,
      contentLength: endByte - startByte,
      offset: startByte,
      stream: stream,
      contentType: 'audio/mp4',
    );
  }
}

// ---------------------------------------------------------------------------
// AUDIO PLAYER HANDLER
// ---------------------------------------------------------------------------
class AudioPlayerHandler extends BaseAudioHandler with SeekHandler {
  final AudioPlayer _player = AudioPlayer(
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
    await _player.setAudioSource(YtStreamAudioSource(track.videoId, _yt));
    
    // CRÍTICO: esperar a que esté en estado ready antes de marcar como preparado
    // Si marcamos como preparado en loading, el play() no produce audio
    await _player.processingStateStream
        .firstWhere((s) => s == ProcessingState.ready || s == ProcessingState.completed)
        .timeout(const Duration(seconds: 15));

    _isPrepared = true;
    _preparedVideoId = track.videoId;
    debugPrint('[Handler] ¡Listo! Player en estado ready, handoff será instantáneo.');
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
      await _player.play();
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
      await _player.setAudioSource(YtStreamAudioSource(videoId, _yt));
      await _player.play();
      debugPrint('[Handler] playTrack: reproduciendo con StreamProxy.');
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