import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';

class SocketService {
  WebSocketChannel? _channel;
  StreamSubscription? _subscription;
  Function(dynamic)? onDataCallback;
  Function(bool)? onConnectionChange;
  bool _isConnected = false;

  bool get isConnected => _isConnected;

  Future<void> connect(String ip, int port) async {
    // Si ya hay conexión activa, desconectar primero
    disconnect();

    try {
      final uri = Uri.parse('ws://$ip:$port');
      print('Intentando conectar a $uri');
      
      _channel = WebSocketChannel.connect(uri);
      
      // Esperar a que el stream esté listo
      await _channel!.ready; 
      
      _isConnected = true;
      if (onConnectionChange != null) onConnectionChange!(true);

      _subscription = _channel!.stream.listen(
        (data) {
          if (onDataCallback != null) {
            try {
              final decoded = jsonDecode(data);
              onDataCallback!(decoded);
            } catch (e) {
              print('Error decodificando JSON: $e');
            }
          }
        },
        onError: (error) {
          print('Error en WebSocket: $error');
          disconnect();
        },
        onDone: () {
          print('WebSocket cerrado por el servidor');
          disconnect();
        },
      );
    } catch (e) {
      print('Error conectando al socket: $e');
      disconnect();
      rethrow; // Re-lanzar para que el provider lo maneje
    }
  }

  void disconnect() {
    _subscription?.cancel();
    _channel?.sink.close();
    _subscription = null;
    _channel = null;
    if (_isConnected) {
      _isConnected = false;
      if (onConnectionChange != null) onConnectionChange!(false);
    }
  }

  void _send(Map<String, dynamic> data) {
    if (_channel != null && _isConnected) {
      try {
        _channel!.sink.add(jsonEncode(data));
      } catch (e) {
        print('Error enviando mensaje: $e');
      }
    }
  }

  // --- Métodos de Protocolo ---

  void requestPairing(String deviceName) {
    _send({
      'type': 'PAIR_REQUEST',
      'deviceName': deviceName,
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

  // Buscar posicion en la cancion
  void seekTo(double seconds) {
    _send({
      'type': 'MUSIC_SEEK',
      'value': seconds,
    });
  }
  // Sincronizar cola con PC
  void syncQueue(List<Map<String, dynamic>> queue) {
    _send({
      'type': 'SYNC_QUEUE',
      'queue': queue,
    });
  }

  // Pedir cola actual al PC
  void getQueue() {
    _send({
      'type': 'GET_QUEUE',
    });
  }

  // Sincronizar ajustes de reproduccion con PC
  void syncSettings(String repeatMode, bool autoplay) {
    _send({
      'type': 'SYNC_SETTINGS',
      'repeatMode': repeatMode,
      'autoplay': autoplay,
    });
  }

  // Sincronizar lista de sugerencias con PC
  void syncSuggestions(List<Map<String, dynamic>> suggestions) {
    _send({
      'type': 'SYNC_SUGGESTIONS',
      'suggestions': suggestions,
    });
  }

  // Desconectar cliente manualmente
  void disconnectClient() {
    _send({
      'type': 'DISCONNECT_CLIENT',
    });
  }
}
