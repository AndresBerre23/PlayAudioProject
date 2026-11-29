import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Puerto del servidor WebSocket de la app de PC (`mi-app-pc/src/main/index.js`).
const int kPcDefaultPort = 47778;

/// Versión del protocolo con la PC (MEJ-23). Debe coincidir con PROTOCOL_VERSION
/// en mi-app-pc/src/main/index.js.
const int kProtocolVersion = 2;

class SocketService {
  WebSocketChannel? _channel;
  StreamSubscription? _subscription;
  Function(dynamic)? onDataCallback;
  Function(bool connected, bool isIntentional)? onConnectionChange;
  bool _isConnected = false;

  // Datos para reconexion automatica
  String? _lastIp;
  int? _lastPort;
  Timer? _reconnectTimer;
  bool _intentionalDisconnect = false;

  bool get isConnected => _isConnected;

  /// Hay una reconexión automática en curso tras perder la conexión.
  bool get isReconnecting => _reconnectTimer?.isActive ?? false;

  Future<void> connect(String ip, int port) async {
    // Cancelar cualquier intento de reconexion previo
    _reconnectTimer?.cancel();
    _intentionalDisconnect = false;

    // Si ya hay conexion activa, desconectar sin activar reconexion
    if (_channel != null) {
      _subscription?.cancel();
      _channel?.sink.close();
      _subscription = null;
      _channel = null;
    }

    // Guardar datos para reconexion
    _lastIp = ip;
    _lastPort = port;

    try {
      final uri = Uri.parse('ws://$ip:$port');
      debugPrint('Conectando a $uri');
      
      _channel = WebSocketChannel.connect(uri);
      await _channel!.ready; 
      
      _isConnected = true;
      if (onConnectionChange != null) onConnectionChange!(true, false);

      _subscription = _channel!.stream.listen(
        (data) {
          if (onDataCallback != null) {
            try {
              final decoded = jsonDecode(data);
              onDataCallback!(decoded);
            } catch (e) {
              debugPrint('Error decodificando JSON: $e');
            }
          }
        },
        onError: (error) {
          debugPrint('Error en WebSocket: $error');
          _handleConnectionLost();
        },
        onDone: () {
          debugPrint('WebSocket cerrado');
          _handleConnectionLost();
        },
      );
    } catch (e) {
      debugPrint('Error conectando al socket: $e');
      _handleConnectionLost();
      rethrow;
    }
  }

  // Manejar perdida de conexion e iniciar reconexion automatica
  void _handleConnectionLost() {
    _subscription?.cancel();
    _channel = null;
    _subscription = null;

    final estabaConectado = _isConnected;
    _isConnected = false;

    if (estabaConectado && onConnectionChange != null) {
      onConnectionChange!(false, false);
    }

    // Reconectar automaticamente si no fue desconexion intencional
    if (!_intentionalDisconnect && _lastIp != null && _lastPort != null) {
      _iniciarReconexion();
    }
  }

  // Reintentar conexion cada 3 segundos
  void _iniciarReconexion() {
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer.periodic(const Duration(seconds: 3), (timer) async {
      if (_isConnected || _intentionalDisconnect) {
        timer.cancel();
        return;
      }
      debugPrint('Reintentando conexion a $_lastIp:$_lastPort...');
      try {
        await connect(_lastIp!, _lastPort!);
        if (_isConnected) {
          timer.cancel();
          debugPrint('Reconexion exitosa');
        }
      } catch (_) {
        // Se reintentara en el siguiente ciclo
      }
    });
  }

  // Desconexion intencional (solo desde boton de PC)
  void disconnect() {
    _intentionalDisconnect = true;
    _reconnectTimer?.cancel();
    _subscription?.cancel();
    _channel?.sink.close();
    _subscription = null;
    _channel = null;
    if (_isConnected) {
      _isConnected = false;
      if (onConnectionChange != null) onConnectionChange!(false, true);
    }
  }

  void _send(Map<String, dynamic> data) {
    if (_channel != null && _isConnected) {
      try {
        _channel!.sink.add(jsonEncode(data));
      } catch (e) {
        debugPrint('Error enviando mensaje: $e');
      }
    }
  }

  // Solicitar estado actual de reproduccion al PC
  void requestCurrentState() {
    _send({'type': 'GET_CURRENT_STATE'});
  }

  /// [token]: el que dio la PC al confiar en este teléfono. [codigo]: el del QR
  /// (un solo uso), para emparejar sin confirmación en la PC (FEAT-04).
  void requestPairing(String deviceId, String deviceName,
      {String? token, String? codigo}) {
    _send({
      'type': 'PAIR_REQUEST',
      'protocolVersion': kProtocolVersion,
      'deviceId': deviceId,
      'deviceName': deviceName,
      if (token != null && token.isNotEmpty) 'token': token,
      if (codigo != null && codigo.isNotEmpty) 'codigo': codigo,
    });
  }

  void setVolume(int value) {
    _send({
      'type': 'SET_VOLUME',
      'value': value,
    });
  }

  void toggleMute() {
    _send({
      'type': 'TOGGLE_MUTE',
    });
  }

  void playMusic(String url) {
    _send({
      'type': 'MUSIC_PLAY',
      'url': url,
    });
  }

  /// Comandos explícitos de reproducción en la PC (MEJ-22).
  void resumeRemote() => _send({'type': 'MUSIC_RESUME'});
  void nextRemote() => _send({'type': 'MUSIC_NEXT'});
  void previousRemote() => _send({'type': 'MUSIC_PREVIOUS'});

  /// Pasa la música del teléfono a la PC (FEAT-01).
  void transferSession(List<Map<String, dynamic>> tracks, double position) =>
      _send({'type': 'TRANSFER_SESSION', 'tracks': tracks, 'position': position});

  void pauseMusic() {
    _send({
      'type': 'MUSIC_PAUSE',
    });
  }

  void setMusicVolume(double value) {
    _send({
      'type': 'SET_MUSIC_VOLUME',
      'value': value,
    });
  }

  void seekTo(double seconds) {
    _send({
      'type': 'MUSIC_SEEK',
      'value': seconds,
    });
  }

  void syncQueue(List<Map<String, dynamic>> queue) {
    _send({
      'type': 'SYNC_QUEUE',
      'queue': queue,
    });
  }

  void getQueue() {
    _send({
      'type': 'GET_QUEUE',
    });
  }

  void syncSettings(String repeatMode, bool autoplay) {
    _send({
      'type': 'SYNC_SETTINGS',
      'repeatMode': repeatMode,
      'autoplay': autoplay,
    });
  }

  void syncPlaybackSettings({
    required int audioQuality,
    required bool skipSilence,
    required bool mixMode,
    required int mixTransitionDuration,
    required List<double> equalizerBands,
  }) {
    _send({
      'type': 'SYNC_PLAYBACK_SETTINGS',
      'audioQuality': audioQuality,
      'skipSilence': skipSilence,
      'mixMode': mixMode,
      'mixTransitionDuration': mixTransitionDuration,
      'equalizerBands': equalizerBands,
    });
  }

  void syncSuggestions(List<Map<String, dynamic>> suggestions) {
    _send({
      'type': 'SYNC_SUGGESTIONS',
      'suggestions': suggestions,
    });
  }

  // Solicitar cola y sugeridas actuales de la PC
  void getQueueAndSuggestions() {
    _send({'type': 'GET_QUEUE_AND_SUGGESTIONS'});
  }

  // Agregar track(s) a la cola de la PC
  void addToQueueRemote(Map<String, dynamic> track) {
    _send({'type': 'ADD_TO_QUEUE', 'track': track});
  }

  // Reproducir un track desde el movil (la PC agrega a cola y genera sugeridas)
  void playTrackFromRemote(Map<String, dynamic> track) {
    _send({'type': 'PLAY_TRACK_FROM_REMOTE', 'track': track});
  }

  // Reproducir una playlist completa desde el movil
  void playPlaylistFromRemote(List<Map<String, dynamic>> tracks) {
    _send({'type': 'PLAY_PLAYLIST_FROM_REMOTE', 'tracks': tracks});
  }

  // Limpiar toda la cola en la PC
  void clearQueueRemote() {
    _send({'type': 'PC_LIMPIAR_COLA'});
  }

  // Reordenar la cola en la PC
  void reorderQueueRemote(int oldIndex, int newIndex) {
    _send({'type': 'REORDER_QUEUE', 'oldIndex': oldIndex, 'newIndex': newIndex});
  }

  // Eliminar track de la cola en la PC por indice
  void removeFromQueueRemote(int index) {
    _send({'type': 'REMOVE_FROM_QUEUE', 'index': index});
  }

  // Toggle autoplay de sugeridas en la PC
  void toggleAutoplaySugeridasRemote() {
    _send({'type': 'TOGGLE_AUTOPLAY_SUGERIDAS'});
  }

  // Recargar sugeridas en la PC
  void reloadSuggestionsRemote() {
    _send({'type': 'RELOAD_SUGGESTIONS'});
  }

  void disconnectClient() {
    _send({
      'type': 'DISCONNECT_CLIENT',
    });
  }
}
