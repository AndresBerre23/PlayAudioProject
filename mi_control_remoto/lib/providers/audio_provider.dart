import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import '../models/track_info.dart';
import '../services/discovery_service.dart';
import '../services/socket_service.dart';
import '../services/youtube_service.dart';

enum ConnectionStatus { disconnected, searching, connecting, waitingForApproval, connected, rejected }
enum RepeatMode { off, list, single }

class AudioProvider with ChangeNotifier {
  final SocketService _socketService = SocketService();
  final DiscoveryService _discoveryService = DiscoveryService();
  
  double _volume = 50;
  bool _isMuted = false;
  ConnectionStatus _status = ConnectionStatus.disconnected;
  String _ip = '';
  
  // Lista de dispositivos
  List<Device> _foundDevices = [];
  StreamSubscription? _discoverySubscription;
  Timer? _discoveryTimer;

  // YouTube & Auth
  final YouTubeService _youtubeService = YouTubeService();
  bool _isLoggedIn = false;
  String _userName = '';
  String _userAvatar = '';
  List<Map<String, String>> _recommendedVideos = [];

  // Cola de reproduccion y track actual
  List<TrackInfo> _queue = [];
  int _currentIndex = -1;
  TrackInfo? _currentTrack;
  RepeatMode _repeatMode = RepeatMode.off;
  double _currentTime = 0;
  double _totalDuration = 0;
  String _currentVideoTitle = '';
  String _currentVideoThumbnail = '';

  // Autoplay sugeridas
  bool _autoplaySugeridas = true;
  List<TrackInfo> _suggestedTracks = [];
  bool _fetchingSugeridas = false;

  // Valoracion del video actual
  String _valoracionActual = 'none';
  double get volume => _volume;
  bool get isMuted => _isMuted;
  bool get isConnected => _status == ConnectionStatus.connected;
  ConnectionStatus get status => _status;
  List<Device> get foundDevices => _foundDevices;
  String get ip => _ip;
  
  // Getters Auth
  bool get isLoggedIn => _isLoggedIn;
  String get userName => _userName;
  String get userAvatar => _userAvatar;
  List<Map<String, String>> get recommendedVideos => _recommendedVideos;

  // Getters Reproductor
  List<TrackInfo> get queue => _queue;
  int get currentIndex => _currentIndex;
  TrackInfo? get currentTrack => _currentTrack;
  RepeatMode get repeatMode => _repeatMode;
  double get currentTime => _currentTime;
  double get totalDuration => _totalDuration;
  String get currentVideoTitle => _currentVideoTitle;
  String get currentVideoThumbnail => _currentVideoThumbnail;
  bool get autoplaySugeridas => _autoplaySugeridas;
  List<TrackInfo> get suggestedTracks => _suggestedTracks;
  bool get fetchingSugeridas => _fetchingSugeridas;
  String get valoracionActual => _valoracionActual;
  YouTubeService get youtubeService => _youtubeService;

  AudioProvider() {
    _socketService.onDataCallback = _onDataReceived;
    _socketService.onConnectionChange = (connected) {
      if (!connected && _status == ConnectionStatus.connected) {
        _status = ConnectionStatus.disconnected;
        notifyListeners();
      }
    };
    // Cargar última IP pero no conectar automáticamente si queremos usar autodescubrimiento
    // Cargar última IP pero no conectar automáticamente si queremos usar autodescubrimiento
    _init(); 
  }

  Future<void> _init() async {
    await tryRestoreSession();
  }

  Future<void> tryRestoreSession() async {
    final account = await _youtubeService.signInSilently();
    if (account != null) {
      _isLoggedIn = true;
      _userName = account.displayName ?? 'Usuario';
      _userAvatar = account.photoUrl ?? '';
      notifyListeners();
      // Cargar recomendaciones
      fetchRecommendations();
    }
  }

  void startDiscovery() {
    _foundDevices.clear();
    _status = ConnectionStatus.searching;
    notifyListeners();

    _discoverySubscription?.cancel();
    _discoverySubscription = _discoveryService.deviceStream.listen((device) {
      // Evitar duplicados
      if (!_foundDevices.any((d) => d.ip == device.ip)) {
        _foundDevices.add(device);
        notifyListeners();
      }
    });

    _discoveryService.startScanning();

    // Detener escaneo visual después de 5s
    _discoveryTimer?.cancel();
    _discoveryTimer = Timer(const Duration(seconds: 5), () {
      if (_status == ConnectionStatus.searching) {
        // Si no se conectó a nadie, volver a desconectado (o mantener lista)
        // Por UX, mejor dejamos la lista visible y estado desconectado
        _status = ConnectionStatus.disconnected; 
        notifyListeners();
      }
    });
  }

  Future<void> connectToDevice(Device device) async {
    await connect(device.ip, port: device.port);
  }

  Future<void> connect(String ip, {int port = 8080}) async {
    _ip = ip;
    _status = ConnectionStatus.connecting;
    notifyListeners();

    try {
      await _socketService.connect(ip, port);
      
      // Conexión socket establecida, ahora pedir permiso
      _status = ConnectionStatus.waitingForApproval;
      notifyListeners();

      // Enviar nombre del dispositivo
      String deviceName = 'Móvil Flutter';
      try {
        deviceName = Platform.localHostname;
      } catch (e) {
        // Fallback si falla obtener hostname
      }
      
      _socketService.requestPairing(deviceName);
      _saveSettings(ip); // Guardar IP para futuro uso rápido

    } catch (e) {
      print('Error en provider connect: $e');
      _status = ConnectionStatus.disconnected;
      notifyListeners();
    }
  }

  void _onDataReceived(dynamic data) {
    if (data['type'] == 'STATE_CHANGED') {
      _volume = (data['volume'] as num).toDouble();
      _isMuted = data['muted'];
      notifyListeners();
    } else if (data['type'] == 'PAIR_ACCEPTED') {
      _status = ConnectionStatus.connected;
      notifyListeners();
    } else if (data['type'] == 'PAIR_REJECTED') {
      _status = ConnectionStatus.rejected;
      notifyListeners();
      _socketService.disconnect();
      Future.delayed(const Duration(seconds: 3), () {
        _status = ConnectionStatus.disconnected;
        notifyListeners();
      });
    } else if (data['type'] == 'MUSIC_PROGRESS') {
      // Progreso del reproductor de la PC
      _currentTime = (data['currentTime'] as num?)?.toDouble() ?? 0;
      _totalDuration = (data['duration'] as num?)?.toDouble() ?? 0;
      // Solo actualizar titulo/thumbnail si no hay track con datos propios
      if (_currentTrack == null) {
        if (data['title'] != null) _currentVideoTitle = data['title'];
        if (data['thumbnail'] != null) _currentVideoThumbnail = data['thumbnail'];
      }
      notifyListeners();
    } else if (data['type'] == 'MUSIC_ENDED') {
      _onTrackEnded();
    }
  }

  void setVolume(double value) {
    if (!isConnected) return;
    _volume = value;
    notifyListeners();
    _socketService.setVolume(value.toInt());
  }

  void toggleMute() {
    if (!isConnected) return;
    _isMuted = !_isMuted;
    notifyListeners();
    _socketService.toggleMute();
  }

  // --- Música Remota ---
  final YoutubeExplode _yt = YoutubeExplode();
  bool _isPlayingMusic = false;
  double _musicVolume = 50;

  bool get isPlayingMusic => _isPlayingMusic;
  double get musicVolume => _musicVolume; // --- Autenticación y Recomendaciones ---

  Future<void> signInWithGoogle() async {
    final account = await _youtubeService.signIn();
    if (account != null) {
      _isLoggedIn = true;
      _userName = account.displayName ?? 'Usuario';
      _userAvatar = account.photoUrl ?? '';
      notifyListeners();
      await fetchRecommendations();
    }
  }

  Future<void> signOut() async {
    await _youtubeService.signOut();
    _isLoggedIn = false;
    _userName = '';
    _userAvatar = '';
    _recommendedVideos = [];
    notifyListeners();
  }

  Future<void> fetchRecommendations() async {
    if (!_isLoggedIn) return;
    try {
      _recommendedVideos = await _youtubeService.getRecommendedVideos();
      notifyListeners();
    } catch (e) {
      debugPrint('Error fetching recommendations: $e');
    }
  }

  // --- Métodos Existentes ---
  Future<List<Video>> searchVideos(String query) async {
    try {
      final searchList = await _yt.search.search(query);
      return searchList.take(10).toList();
    } catch (e) {
      print('Error buscando videos: $e');
      return [];
    }
  }

  // Reproducir un track especifico
  void playTrack(TrackInfo track, {bool addToQueueIfPlaying = false}) {
    if (!isConnected) return;
    if (addToQueueIfPlaying && _isPlayingMusic) {
      _queue.add(track);
      notifyListeners();
      return;
    }
    _currentTrack = track;
    _currentVideoTitle = track.title;
    _currentVideoThumbnail = track.thumbnailUrl;
    _currentTime = 0;
    _totalDuration = 0;
    // Agregar a cola si no esta, o actualizar indice
    final idx = _queue.indexWhere((t) => t.videoId == track.videoId);
    if (idx == -1) {
      _queue.add(track);
      _currentIndex = _queue.length - 1;
    } else {
      _currentIndex = idx;
    }
    _isPlayingMusic = true;
    notifyListeners();
    _socketService.playMusic(track.url);
    // Buscar sugeridas basadas en el track actual
    _buscarSugeridas(track);
    // Consultar valoracion del video
    _consultarValoracion(track.videoId);
  }

  // Mantener compatibilidad con llamadas existentes
  void playMusic(String videoUrl) {
    if (!isConnected) return;
    _isPlayingMusic = true;
    _currentTime = 0;
    _totalDuration = 0;
    notifyListeners();
    _socketService.playMusic(videoUrl);
  }

  void pauseMusic() {
    if (!isConnected) return;
    _isPlayingMusic = false;
    notifyListeners();
    _socketService.pauseMusic();
  }

  // Alternar play/pause
  void togglePlayPause() {
    if (_isPlayingMusic) {
      pauseMusic();
    } else {
      // Si hay track actual, reanudar
      if (_currentTrack != null) {
        _isPlayingMusic = true;
        notifyListeners();
        _socketService.playMusic(_currentTrack!.url);
      }
    }
  }

  // Siguiente cancion
  void nextTrack() {
    if (_queue.isEmpty && _suggestedTracks.isEmpty) return;
    if (_repeatMode == RepeatMode.single) {
      // Repetir misma cancion
      if (_currentTrack != null) playTrack(_currentTrack!);
      return;
    }
    if (_currentIndex < _queue.length - 1) {
      _currentIndex++;
      playTrack(_queue[_currentIndex]);
    } else if (_repeatMode == RepeatMode.list) {
      _currentIndex = 0;
      playTrack(_queue[_currentIndex]);
    } else if (_autoplaySugeridas && _suggestedTracks.isNotEmpty) {
      // Mover primera sugerida a la cola y reproducirla
      final sugerida = _suggestedTracks.removeAt(0);
      _queue.add(sugerida);
      _currentIndex = _queue.length - 1;
      playTrack(sugerida);
    }
  }

  // Cancion anterior
  void previousTrack() {
    if (_queue.isEmpty) return;
    // Si llevamos mas de 3s, reiniciar la cancion actual
    if (_currentTime > 3) {
      seekTo(0);
      return;
    }
    if (_currentIndex > 0) {
      _currentIndex--;
      playTrack(_queue[_currentIndex]);
    } else if (_repeatMode == RepeatMode.list) {
      _currentIndex = _queue.length - 1;
      playTrack(_queue[_currentIndex]);
    }
  }

  // Buscar posicion en la cancion
  void seekTo(double seconds) {
    if (!isConnected) return;
    _currentTime = seconds;
    notifyListeners();
    _socketService.seekTo(seconds);
  }

  // Cambiar modo de repeticion
  void toggleRepeatMode() {
    switch (_repeatMode) {
      case RepeatMode.off:
        _repeatMode = RepeatMode.list;
        break;
      case RepeatMode.list:
        _repeatMode = RepeatMode.single;
        break;
      case RepeatMode.single:
        _repeatMode = RepeatMode.off;
        break;
    }
    notifyListeners();
  }

  // Agregar a la cola
  void addToQueue(TrackInfo track) {
    _queue.add(track);
    notifyListeners();
  }

  // Eliminar de la cola
  void removeFromQueue(int index) {
    if (index < 0 || index >= _queue.length) return;
    if (index == _currentIndex) return; // No eliminar cancion actual
    _queue.removeAt(index);
    if (index < _currentIndex) _currentIndex--;
    notifyListeners();
  }

  // Cuando termina una cancion
  void _onTrackEnded() {
    if (_repeatMode == RepeatMode.single && _currentTrack != null) {
      // Repetir: volver al inicio y reanudar
      _currentTime = 0;
      _isPlayingMusic = true;
      notifyListeners();
      // Re-enviar play con la misma URL para reiniciar
      _socketService.playMusic(_currentTrack!.url);
    } else {
      nextTrack();
    }
  }

  void setMusicVolume(double value) {
    if (!isConnected) return;
    _musicVolume = value;
    notifyListeners();
    _socketService.setMusicVolume(value);
  }

  Future<void> _saveSettings(String ip) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('server_ip', ip);
  }
  
  // Alternar autoplay sugeridas
  void toggleAutoplaySugeridas() {
    _autoplaySugeridas = !_autoplaySugeridas;
    notifyListeners();
  }

  // Consultar valoracion del video actual
  Future<void> _consultarValoracion(String videoId) async {
    if (!_isLoggedIn) {
      _valoracionActual = 'none';
      notifyListeners();
      return;
    }
    _valoracionActual = await _youtubeService.obtenerValoracion(videoId);
    notifyListeners();
  }

  // Dar like al video actual
  Future<bool> darLikeActual() async {
    if (_currentTrack == null || !_isLoggedIn) return false;
    final videoId = _currentTrack!.videoId;
    if (_valoracionActual == 'like') {
      // Quitar like
      final ok = await _youtubeService.quitarValoracion(videoId);
      if (ok) { _valoracionActual = 'none'; notifyListeners(); }
      return ok;
    } else {
      final ok = await _youtubeService.darLike(videoId);
      if (ok) { _valoracionActual = 'like'; notifyListeners(); }
      return ok;
    }
  }

  // Dar dislike al video actual
  Future<bool> darDislikeActual() async {
    if (_currentTrack == null || !_isLoggedIn) return false;
    final videoId = _currentTrack!.videoId;
    if (_valoracionActual == 'dislike') {
      // Quitar dislike
      final ok = await _youtubeService.quitarValoracion(videoId);
      if (ok) { _valoracionActual = 'none'; notifyListeners(); }
      return ok;
    } else {
      final ok = await _youtubeService.darDislike(videoId);
      if (ok) { _valoracionActual = 'dislike'; notifyListeners(); }
      return ok;
    }
  }

  // Buscar canciones similares usando youtube_explode
  Future<void> _buscarSugeridas(TrackInfo track) async {
    _fetchingSugeridas = true;
    notifyListeners();
    try {
      // Buscar con titulo limpio (sin caracteres especiales)
      final tituloLimpio = track.title
          .replaceAll(RegExp(r'[^\w\s]'), '')
          .trim();
      final query = tituloLimpio.isNotEmpty ? tituloLimpio : track.title;
      final searchList = await _yt.search.search(query);
      final nuevasSugeridas = <TrackInfo>[];
      for (final video in searchList.take(15)) {
        // No agregar si ya esta en cola o es la actual
        final yaEnCola = _queue.any((t) => t.videoId == video.id.value);
        final esActual = track.videoId == video.id.value;
        if (!yaEnCola && !esActual) {
          nuevasSugeridas.add(TrackInfo.desdeVideo(
            videoId: video.id.value,
            title: video.title,
            author: video.author,
            thumbnailUrl: video.thumbnails.mediumResUrl,
          ));
        }
      }
      // Si no encontramos nada, intentar con solo el autor
      if (nuevasSugeridas.isEmpty && track.author.isNotEmpty) {
        final searchAutor = await _yt.search.search(track.author);
        for (final video in searchAutor.take(10)) {
          final yaEnCola = _queue.any((t) => t.videoId == video.id.value);
          final esActual = track.videoId == video.id.value;
          if (!yaEnCola && !esActual) {
            nuevasSugeridas.add(TrackInfo.desdeVideo(
              videoId: video.id.value,
              title: video.title,
              author: video.author,
              thumbnailUrl: video.thumbnails.mediumResUrl,
            ));
          }
        }
      }
      _suggestedTracks = nuevasSugeridas;
    } catch (e) {
      debugPrint('Error buscando sugeridas: $e');
    }
    _fetchingSugeridas = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _yt.close();
    _socketService.disconnect();
    super.dispose();
  }
}
