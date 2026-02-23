import 'dart:async';
import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:rxdart/rxdart.dart';
import '../models/track_info.dart';

class AudioPlayerHandler extends BaseAudioHandler with SeekHandler {
  final AudioPlayer _player = AudioPlayer();
  
  TrackInfo? _currentTrack;
  final _playbackState = BehaviorSubject<PlaybackState>();
  
  Function()? _onNextCallback;
  Function()? _onPreviousCallback;
  Function()? _onStopCallback;
  
  Stream<Duration?> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;
  
  AudioPlayerHandler() {
    _init();
  }
  
  void _init() {
    _player.playbackEventStream.listen(_broadcastState);
    _player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        _onNextCallback?.call();
      }
    });
  }
  
  void _broadcastState(PlaybackEvent event) {
    final playing = _player.playing;
    
    AudioProcessingState processingState;
    switch (_player.processingState) {
      case ProcessingState.idle:
        processingState = AudioProcessingState.idle;
        break;
      case ProcessingState.loading:
        processingState = AudioProcessingState.loading;
        break;
      case ProcessingState.buffering:
        processingState = AudioProcessingState.buffering;
        break;
      case ProcessingState.ready:
        processingState = AudioProcessingState.ready;
        break;
      case ProcessingState.completed:
        processingState = AudioProcessingState.completed;
        break;
    }
    
    final state = PlaybackState(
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
    );
    
    _playbackState.add(state);
    playbackState.add(state);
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
  
  @override
  Future<void> play() async {
    await _player.play();
  }
  
  @override
  Future<void> pause() async {
    await _player.pause();
  }
  
  @override
  Future<void> stop() async {
    await _player.stop();
    _onStopCallback?.call();
    await super.stop();
  }
  
  @override
  Future<void> seek(Duration position) async {
    await _player.seek(position);
  }
  
  @override
  Future<void> skipToNext() async {
    _onNextCallback?.call();
  }
  
  @override
  Future<void> skipToPrevious() async {
    _onPreviousCallback?.call();
  }
  
  @override
  Future<void> skipToQueueItem(int index) async {}
  
  Future<void> playTrack(TrackInfo track, String audioUrl) async {
    _currentTrack = track;
    
    final item = MediaItem(
      id: track.videoId,
      title: track.title,
      artist: track.author,
      artUri: track.thumbnailUrl.isNotEmpty ? Uri.tryParse(track.thumbnailUrl) : null,
      duration: track.duration,
    );
    
    mediaItem.add(item);
    
    // Agregar headers para simular un navegador real y evitar 403
    final audioSource = AudioSource.uri(
      Uri.parse(audioUrl),
      headers: {
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
        'Accept': '*/*',
        'Referer': 'https://www.youtube.com/',
      },
    );
    
    await _player.setAudioSource(audioSource);
    await _player.play();
  }
  
  Future<void> setVolume(double volume) async {
    await _player.setVolume(volume);
  }
  
  Future<void> seekToPosition(double seconds) async {
    await _player.seek(Duration(seconds: seconds.round()));
  }
  
  TrackInfo? get currentTrack => _currentTrack;
  bool get isPlaying => _player.playing;
  Duration get position => _player.position;
  Duration? get duration => _player.duration;
  
  @override
  Future<void> onTaskRemoved() async {
    await stop();
    await _player.dispose();
    await super.onTaskRemoved();
  }
  
  void dispose() {
    _player.dispose();
    _playbackState.close();
  }
}
