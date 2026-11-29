import 'dart:async';
import 'dart:convert';
import 'dart:io';

class Device {
  final String hostname;
  final String ip;
  final int port;

  Device({required this.hostname, required this.ip, required this.port});
}

class DiscoveryService {
  RawDatagramSocket? _socket;
  final int _discoveryPort = 47777;
  final _deviceStreamController = StreamController<Device>.broadcast();

  Stream<Device> get deviceStream => _deviceStreamController.stream;

  Future<void> startScanning() async {
    try {
      print('Discovery: Starting scan...');
      _socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      _socket?.broadcastEnabled = true;

      _socket?.listen((RawSocketEvent event) {
        if (event == RawSocketEvent.read) {
          final datagram = _socket?.receive();
          if (datagram != null) {
            try {
              final message = utf8.decode(datagram.data);
              final data = json.decode(message);
              
              if (data['type'] == 'DISCOVER_RESPONSE') {
                print('Discovery: Found device ${data['hostname']} at ${data['ip']}');
                _deviceStreamController.add(Device(
                  hostname: data['hostname'],
                  // La IP de origen del paquete: la que anuncia la PC puede ser
                  // la de una VPN, Hyper-V o WSL (BUG-29)
                  ip: datagram.address.address,
                  port: data['port']
                ));
              }
            } catch (e) {
              print('Discovery: Error parsing message: $e');
            }
          }
        }
      });

      // Enviar solicitud de broadcast
      final request = 'DISCOVER_PLAYAUDIO_REQUEST';
      final data = utf8.encode(request);
      
      // Enviar varias veces por si se pierde algún paquete UDP
      for (int i = 0; i < 3; i++) {
        _socket?.send(data, InternetAddress('255.255.255.255'), _discoveryPort);
        await Future.delayed(const Duration(milliseconds: 500));
      }

      // Parar después de 5 segundos
      Future.delayed(const Duration(seconds: 5), stopScanning);
      
    } catch (e) {
      print('Discovery: Error starting scan: $e');
    }
  }

  void stopScanning() {
    _socket?.close();
    _socket = null;
    print('Discovery: Scan stopped');
  }
}
