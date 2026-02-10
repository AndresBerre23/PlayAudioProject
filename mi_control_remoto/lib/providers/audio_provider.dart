import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/socket_service.dart';

class AudioProvider with ChangeNotifier {
  final SocketService _socketService = SocketService();
  double _volume = 50;
  bool _isMuted = false;
  bool _isConnected = false;
  String _ip = '';
  String _port = '8080';

  double get volume => _volume;
  bool get isMuted => _isMuted;
  bool get isConnected => _isConnected;
  String get ip => _ip;

  AudioProvider() {
    _loadSettings();
    _socketService.onDataCallback = _onDataReceived;
    _socketService.onDisconnectCallback = () {
      _isConnected = false;
      notifyListeners();
    };
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _ip = prefs.getString('server_ip') ?? '';
    if (_ip.isNotEmpty) {
      connect(_ip);
    }
  }

  Future<void> saveSettings(String ip) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('server_ip', ip);
    _ip = ip;
    connect(ip);
  }

  DateTime _lastVolumeUpdate = DateTime.now();

  void connect(String ip) {
    _ip = ip;
    _socketService.connect(ip, _port);
    // No asumimos conexión inmediata, esperamos al callback
    notifyListeners();
  }

  void _onDataReceived(dynamic data) {
    if (data['type'] == 'STATE_CHANGED') {
      _volume = (data['volume'] as num).toDouble();
      _isMuted = data['muted'];
      _isConnected = true;
      notifyListeners();
    }
  }

  void setVolume(double value) {
    _volume = value;
    notifyListeners();
    
    // Throttling: Enviar máximo una vez cada 100ms
    if (DateTime.now().difference(_lastVolumeUpdate).inMilliseconds > 100) {
      _lastVolumeUpdate = DateTime.now();
      _socketService.setVolume(value.toInt());
    }
  }

  void toggleMute() {
    _isMuted = !_isMuted;
    notifyListeners();
    _socketService.toggleMute();
  }
  
  @override
  void dispose() {
    _socketService.disconnect();
    super.dispose();
  }
}
