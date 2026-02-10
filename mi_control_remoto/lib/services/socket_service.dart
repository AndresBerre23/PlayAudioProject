import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';

class SocketService {
  WebSocketChannel? _channel;
  Function(dynamic)? onDataCallback;
  Function()? onDisconnectCallback;

  bool get isConnected => _channel != null;

  void connect(String ip, String port) {
    if (_channel != null) {
      _channel!.sink.close();
    }
    try {
      final uri = Uri.parse('ws://$ip:$port');
      _channel = WebSocketChannel.connect(uri);
      print('Conectando a $uri');

      _channel!.stream.listen(
        (message) {
          if (onDataCallback != null) {
            onDataCallback!(jsonDecode(message));
          }
        },
        onDone: () {
          print('WebSocket cerrado');
          _channel = null;
          if (onDisconnectCallback != null) onDisconnectCallback!();
        },
        onError: (error) {
          print('Error WebSocket: $error');
          _channel = null;
          if (onDisconnectCallback != null) onDisconnectCallback!();
        },
      );
    } catch (e) {
      print('Error al conectar: $e');
      _channel = null;
    }
  }

  void disconnect() {
    if (_channel != null) {
      _channel!.sink.close();
      _channel = null;
    }
  }

  void setVolume(int volume) {
    if (_channel != null) {
      _channel!.sink.add(jsonEncode({'type': 'SET_VOLUME', 'value': volume}));
    }
  }

  void toggleMute() {
    if (_channel != null) {
      _channel!.sink.add(jsonEncode({'type': 'TOGGLE_MUTE'}));
    }
  }
}
