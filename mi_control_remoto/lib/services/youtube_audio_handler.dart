import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';

import '../models/track_info.dart';
import 'motor_youtube.dart';

/// AudioHandler del modo local. Su motor es el reproductor oficial de YouTube
/// ([MotorYoutube]). Es la única fuente de sonido del teléfono: la notificación,
/// la pantalla de bloqueo, los auriculares y la UI hablan con este handler.
///
/// Reglas que salen de las pruebas (docs/DECISION_MOTOR_AUDIO.md):
/// - Se publica "sonando" en cuanto se pide una canción, con la app todavía
///   abierta, para que audio_service arranque el servicio en primer plano a
///   tiempo. Si arranca con la app en el fondo, Android 16 silencia el audio.
/// - "Cargando" no cuenta como pausa, y el servicio no se suelta al pausar
///   (`androidStopForegroundOnPause: false` en main.dart).
class YoutubeAudioHandler extends BaseAudioHandler with SeekHandler {
  final MotorYoutube motor;

  TrackInfo? _pistaActual;
  String _videoIdCargado = '';
  bool _finAvisado = false;
  double _tiempo = 0;
  double _duracion = 0;

  VoidCallback? _onNext;
  VoidCallback? _onPrevious;
  VoidCallback? _onCompleted;
  void Function(String videoId, int codigo)? _onError;

  final _progreso = StreamController<(double tiempo, double duracion)>.broadcast();

  // --- Modo remoto (FEAT-02): el teléfono no suena; la notificación refleja
  // lo que suena en la PC y sus botones la controlan ---
  bool _modoRemoto = false;
  bool _servicioActivo = false;
  void Function(String accion, double? segundos)? _onRemoto;

  bool get modoRemoto => _modoRemoto;

  /// Posición y duración (en segundos) de la canción actual, una vez por segundo.
  Stream<(double tiempo, double duracion)> get progreso => _progreso.stream;

  TrackInfo? get pistaActual => _pistaActual;

  YoutubeAudioHandler(this.motor) {
    motor.estados.listen(_alCambiarEstado);
    motor.errores.listen((e) {
      if (e.$2 == _videoIdCargado || e.$2.isEmpty) _onError?.call(_videoIdCargado, e.$1);
    });
  }

  void setCallbacks({
    VoidCallback? onNext,
    VoidCallback? onPrevious,
    VoidCallback? onCompleted,
    void Function(String videoId, int codigo)? onError,
  }) {
    _onNext = onNext;
    _onPrevious = onPrevious;
    _onCompleted = onCompleted;
    _onError = onError;
  }

  /// Acciones de la notificación en modo remoto: 'play', 'pause', 'next',
  /// 'previous', 'seek' (con segundos).
  void setRemoteCallback(void Function(String accion, double? segundos)? callback) {
    _onRemoto = callback;
  }

  /// Publica en la notificación lo que suena en la PC. El servicio en primer
  /// plano solo puede arrancar con la app abierta ([appEnPrimerPlano]); una vez
  /// activo se mantiene, así la notificación sigue disponible mientras se juega.
  void mostrarEstadoPc({
    required String videoId,
    required String titulo,
    required String autor,
    required String miniatura,
    required double tiempo,
    required double duracion,
    required bool sonando,
    required bool appEnPrimerPlano,
  }) {
    _modoRemoto = true;
    final item = mediaItem.value;
    final durMs = (duracion * 1000).round();
    if (item == null ||
        item.id != videoId ||
        item.title != titulo ||
        (durMs > 0 && item.duration?.inMilliseconds != durMs)) {
      mediaItem.add(MediaItem(
        id: videoId.isNotEmpty ? videoId : titulo,
        title: titulo,
        artist: autor,
        artUri: miniatura.isNotEmpty ? Uri.tryParse(miniatura) : null,
        duration: durMs > 0 ? Duration(milliseconds: durMs) : null,
      ));
    }
    _tiempo = tiempo;
    final puedeMostrarSonando = sonando && (_servicioActivo || appEnPrimerPlano);
    if (puedeMostrarSonando) _servicioActivo = true;
    _publicar(playing: puedeMostrarSonando, estado: AudioProcessingState.ready);
  }

  /// Quita la notificación del modo remoto (sin pausar la PC).
  void salirModoRemoto() {
    if (!_modoRemoto) return;
    _modoRemoto = false;
    _servicioActivo = false;
    _publicar(playing: false, estado: AudioProcessingState.idle);
  }

  /// Carga [track] y la reproduce desde [inicio] segundos.
  Future<void> reproducir(TrackInfo track, {double inicio = 0}) async {
    salirModoRemoto();
    _pistaActual = track;
    _videoIdCargado = track.videoId;
    _finAvisado = false;
    _tiempo = inicio;
    _duracion = track.duration?.inSeconds.toDouble() ?? 0;
    mediaItem.add(MediaItem(
      id: track.videoId,
      title: track.title,
      artist: track.author,
      artUri: track.thumbnailUrl.isNotEmpty ? Uri.tryParse(track.thumbnailUrl) : null,
      duration: track.duration,
    ));
    _publicar(playing: true, estado: AudioProcessingState.loading);
    await motor.cargar(track.videoId, inicio: inicio);
  }

  void _alCambiarEstado(EstadoMotor e) {
    if (_modoRemoto) return;
    // Tras cambiar de canción pueden llegar reportes atrasados del video anterior
    if (e.videoId.isNotEmpty && e.videoId != _videoIdCargado) return;
    if (playbackState.value.processingState == AudioProcessingState.idle) return;

    _tiempo = e.tiempo;
    if (e.duracion > 0 && (e.duracion - _duracion).abs() > 0.5) {
      _duracion = e.duracion;
      final item = mediaItem.value;
      if (item != null) {
        mediaItem.add(item.copyWith(duration: Duration(milliseconds: (e.duracion * 1000).round())));
      }
    }
    _progreso.add((_tiempo, _duracion));

    final sonandoAntes = playbackState.value.playing;
    switch (e.estado) {
      case EstadoYoutube.sonando:
        _publicar(playing: true, estado: AudioProcessingState.ready);
      case EstadoYoutube.pausado:
        _publicar(playing: false, estado: AudioProcessingState.ready);
      case EstadoYoutube.cargando:
        _publicar(playing: sonandoAntes, estado: AudioProcessingState.buffering);
      case EstadoYoutube.terminado:
        // Se mantiene "sonando" mientras el provider carga la siguiente: si no
        // hay siguiente, el provider llama a pause().
        _publicar(playing: sonandoAntes, estado: AudioProcessingState.completed);
        if (!_finAvisado) {
          _finAvisado = true;
          _onCompleted?.call();
        }
      default:
        _publicar(playing: sonandoAntes, estado: AudioProcessingState.loading);
    }
  }

  void _publicar({required bool playing, required AudioProcessingState estado}) {
    playbackState.add(PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        playing ? MediaControl.pause : MediaControl.play,
        MediaControl.skipToNext,
        MediaControl.stop,
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
      },
      androidCompactActionIndices: const [0, 1, 2],
      processingState: estado,
      playing: playing,
      updatePosition: Duration(milliseconds: (_tiempo * 1000).round()),
      speed: 1.0,
    ));
  }

  @override
  Future<void> play() async {
    if (_modoRemoto) {
      _publicar(playing: true, estado: AudioProcessingState.ready);
      _onRemoto?.call('play', null);
      return;
    }
    final pista = _pistaActual;
    if (pista == null) return;
    if (playbackState.value.processingState == AudioProcessingState.idle) {
      await reproducir(pista, inicio: _tiempo);
      return;
    }
    _publicar(playing: true, estado: playbackState.value.processingState);
    await motor.reproducir();
  }

  @override
  Future<void> pause() async {
    if (_modoRemoto) {
      _publicar(playing: false, estado: AudioProcessingState.ready);
      _onRemoto?.call('pause', null);
      return;
    }
    _publicar(playing: false, estado: playbackState.value.processingState);
    await motor.pausar();
  }

  @override
  Future<void> seek(Duration position) async {
    if (_modoRemoto) {
      _onRemoto?.call('seek', position.inMilliseconds / 1000);
      return;
    }
    _tiempo = position.inMilliseconds / 1000;
    _publicar(playing: playbackState.value.playing, estado: playbackState.value.processingState);
    await motor.irA(_tiempo);
  }

  @override
  Future<void> skipToNext() async =>
      _modoRemoto ? _onRemoto?.call('next', null) : _onNext?.call();

  @override
  Future<void> skipToPrevious() async =>
      _modoRemoto ? _onRemoto?.call('previous', null) : _onPrevious?.call();

  /// Detiene la música y el servicio (desaparece la notificación).
  @override
  Future<void> stop() async {
    // Botón "detener" de la notificación en modo remoto: pausa la PC y la quita
    if (_modoRemoto) {
      _onRemoto?.call('pause', null);
      salirModoRemoto();
      return;
    }
    await motor.pausar();
    _publicar(playing: false, estado: AudioProcessingState.idle);
    await super.stop();
  }

  /// Al cerrar la app desde recientes Android destruye la pantalla y, con ella,
  /// el WebView que reproduce: la música no puede seguir. Se detiene el servicio
  /// para no dejar una notificación "sonando" sin audio (probado en el
  /// prototipo, ver docs/DECISION_MOTOR_AUDIO.md).
  @override
  Future<void> onTaskRemoved() async {
    // En modo remoto la música está en la PC: cerrar la app no debe pausarla
    if (_modoRemoto) {
      salirModoRemoto();
      return;
    }
    await stop();
  }

  /// Volumen del reproductor, de 0 a 100.
  Future<void> volumen(int valor) => motor.volumen(valor);
}
