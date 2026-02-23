import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import 'package:audio_service/audio_service.dart';
import '../models/track_info.dart';
import '../services/discovery_service.dart';
import '../services/socket_service.dart';
import '../services/youtube_service.dart';
import '../services/lyrics_service.dart';
import '../services/audio_player_handler.dart';
import '../main.dart';
import '../screens/home_screen.dart';
import '../screens/music_screen.dart';

// Modelo simple para Playlists en UI
class Playlist {
  final String id;
  final String title;
  final String author;
  final String thumbnailUrl;

  Playlist(this.id, this.title, this.author, this.thumbnailUrl);
}

enum ConnectionStatus { disconnected, searching, connecting, waitingForApproval, connected, rejected, localMode }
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

  // Modo local (Este dispositivo)
  bool _isLocalMode = false;
  bool get isLocalMode => _isLocalMode;
  YoutubePlayerController? _localPlayerController;
  YoutubePlayerController? get localPlayerController => _localPlayerController;
  
  void setGlobalController(YoutubePlayerController? controller) {
    _localPlayerController = controller;
    notifyListeners();
  }
  
  // Control del reproductor global (expandir/minimizar)
  VoidCallback? _onExpandPlayer;
  void setExpandPlayerCallback(VoidCallback? callback) {
    _onExpandPlayer = callback;
  }
  
  void expandPlayer() {
    _onExpandPlayer?.call();
  }
  
  // Video fondo preference
  bool _videoFondoActivo = false;
  bool get videoFondoActivo => _videoFondoActivo;
  
  void setVideoFondoActivo(bool value) {
    _videoFondoActivo = value;
    notifyListeners();
    _guardarVideoFondoPreference();
  }
  
  Future<void> _guardarVideoFondoPreference() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('videoFondoActivo', _videoFondoActivo);
  }
  
  Future<void> _cargarVideoFondoPreference() async {
    final prefs = await SharedPreferences.getInstance();
    _videoFondoActivo = prefs.getBool('videoFondoActivo') ?? _isLocalMode;
  }
  
  // Audio Handler para notificación
  AudioHandler? _audioHandler;
  AudioHandler? get audioHandler => _audioHandler;
  bool _isBackgroundAudioActive = false;
  bool get isBackgroundAudioActive => _isBackgroundAudioActive;

  // Autoplay sugeridas
  bool _autoplaySugeridas = true;
  List<TrackInfo> _suggestedTracks = [];
  bool _fetchingSugeridas = false;

  // Historial de reproducciones
  Map<String, int> _historialReproducciones = {};
  List<TrackInfo> _recientes = [];
  List<Map<String, String>> _likedVideos = [];

  // Letras Sincronizadas
  List<LrcLine>? _currentLyrics;
  bool _isLoadingLyrics = false;
  String _lastLyricsKey = ''; // Para no buscar repetidas veces la misma cancion

  // Settings de Reproduccion
  int _audioQuality = 1; // 0=baja, 1=media, 2=alta
  List<double> _equalizerBands = List.filled(10, 0.0);
  String _equalizerPreset = 'Personalizado';
  bool _skipSilence = false;
  bool _mixMode = false;
  int _mixTransitionDuration = 5; // 3-15 segundos

  // Presets de ecualizador
  static const Map<String, List<double>> _equalizerPresets = {
    'Normal': [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    'Rock': [4, 3, 2, 0, -1, -1, 0, 2, 3, 4],
    'Pop': [-1, 1, 3, 4, 3, 1, -1, -1, -1, -1],
    'Jazz': [3, 2, 1, 2, -1, -1, 0, 1, 2, 3],
    'Clásica': [4, 3, 2, 1, -1, -1, 0, 2, 3, 4],
    'Bass Boost': [5, 4, 3, 1, 0, 0, 0, 0, 0, 0],
    'Electronic': [4, 3, 1, 0, -2, -1, 0, 2, 4, 5],
    'Personalizado': [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
  };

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
  List<TrackInfo> get recientes => _recientes;
  List<TrackInfo> get masEscuchadas => _getMasEscuchadas();
  List<Map<String, String>> get likedVideos => _likedVideos;
  List<LrcLine>? get currentLyrics => _currentLyrics;
  bool get isLoadingLyrics => _isLoadingLyrics;
  String get valoracionActual => _valoracionActual;
  YouTubeService get youtubeService => _youtubeService;

  // Getters Settings
  int get audioQuality => _audioQuality;
  List<double> get equalizerBands => _equalizerBands;
  String get equalizerPreset => _equalizerPreset;
  bool get skipSilence => _skipSilence;
  bool get mixMode => _mixMode;
  int get mixTransitionDuration => _mixTransitionDuration;
  Map<String, List<double>> get equalizerPresets => _equalizerPresets;

  AudioProvider({AudioHandler? audioHandler}) {
    // Asignar audioHandler directamente si se proporciona
    if (audioHandler != null) {
      _audioHandler = audioHandler;
      debugPrint('[AudioProvider] AudioHandler asignado en constructor');
      _setupAudioHandlerCallbacks();
    } else {
      debugPrint('[AudioProvider] ADVERTENCIA: audioHandler es null en constructor');
    }
    
    _socketService.onDataCallback = _onDataReceived;
    _socketService.onConnectionChange = (connected, isIntentional) {
      if (connected && _status != ConnectionStatus.connected) {
        // Reconexion exitosa: re-emparejarse y pedir estado
        _status = ConnectionStatus.connecting;
        notifyListeners();
        _socketService.requestPairing(_ultimoNombreDispositivo);
        Future.delayed(const Duration(milliseconds: 500), () {
          if (_socketService.isConnected) {
            _socketService.getQueue();
            _socketService.requestCurrentState();
            _syncSettings();
            _syncSuggestions();
          }
        });
      } else if (!connected && _status == ConnectionStatus.connected) {
        if (isIntentional) {
          _status = ConnectionStatus.disconnected;
          notifyListeners();
          
          // Volver a HomeScreen solo si fue intencional
          navigatorKey.currentState?.pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const HomeScreen()),
            (Route<dynamic> route) => false,
          );
        } else {
          // Desconexion involuntaria: pasar a connecting para mostrar que intenta reconectar
          _status = ConnectionStatus.connecting;
          notifyListeners();
        }
      }
    };
    _init(); 
  }

  String _ultimoNombreDispositivo = 'Movil Flutter';
  Future<void> _init() async {
    // Cargar settings primero
    await _cargarSettings();
    // Cargar historial
    await _cargarHistorial();
    // Iniciar ambas tareas en paralelo (no awaitamos tryRestoreSession para no bloquear checkAutoConnect)
    tryRestoreSession();
    _checkAutoConnect();
    // Configurar audio handler para notificaciones
    _setupAudioHandler();
  }
  
  void _setupAudioHandlerCallbacks() {
    if (_audioHandler != null && _audioHandler is AudioPlayerHandler) {
      debugPrint('[AudioProvider] _setupAudioHandlerCallbacks: Configurando callbacks');
      final playerHandler = _audioHandler as AudioPlayerHandler;
      playerHandler.setCallbacks(
        onNext: () => nextTrack(),
        onPrevious: () => previousTrack(),
        onStop: () {
          _isBackgroundAudioActive = false;
          notifyListeners();
        },
      );
    } else {
      debugPrint('[AudioProvider] _setupAudioHandlerCallbacks: _audioHandler es null o no es AudioPlayerHandler');
    }
  }
  
  void _setupAudioHandler() {
    // Este método ya no se usa - la configuración se hace en el constructor
    debugPrint('[AudioProvider] _setupAudioHandler llamado (método legacy)');
  }

  // Cargar settings desde SharedPreferences
  Future<void> _cargarSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _audioQuality = prefs.getInt('audioQuality') ?? 1;
      _skipSilence = prefs.getBool('skipSilence') ?? false;
      _mixMode = prefs.getBool('mixMode') ?? false;
      _mixTransitionDuration = prefs.getInt('mixTransitionDuration') ?? 5;
      
      // Cargar preset
      _equalizerPreset = prefs.getString('equalizerPreset') ?? 'Normal';
      _equalizerBands = List<double>.from(
        prefs.getStringList('equalizerBands')?.map((e) => double.tryParse(e) ?? 0.0) 
        ?? _equalizerPresets[_equalizerPreset] ?? List.filled(10, 0.0)
      );
    } catch (e) {
      debugPrint('Error cargando settings: $e');
    }
  }

  // Guardar settings en SharedPreferences
  Future<void> _guardarSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('audioQuality', _audioQuality);
      await prefs.setBool('skipSilence', _skipSilence);
      await prefs.setBool('mixMode', _mixMode);
      await prefs.setInt('mixTransitionDuration', _mixTransitionDuration);
      await prefs.setString('equalizerPreset', _equalizerPreset);
      await prefs.setStringList('equalizerBands', _equalizerBands.map((e) => e.toString()).toList());
    } catch (e) {
      debugPrint('Error guardando settings: $e');
    }
  }

  // Auto-conectar si hay IP guardada
  Future<void> _checkAutoConnect() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastIp = prefs.getString('last_ip');
      if (lastIp != null && lastIp.isNotEmpty) {
        debugPrint('Auto-conectando a ultima IP: $lastIp');
        // Usamos connect directamente
        connect(lastIp);
      }
    } catch (e) {
      debugPrint('Error en auto-connect: $e');
    }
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
    // Si ya estamos conectados o intentando conectar, no interrumpir
    if (_status == ConnectionStatus.connected || 
        _status == ConnectionStatus.connecting || 
        _status == ConnectionStatus.waitingForApproval) {
      return;
    }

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
      String deviceName = 'Movil Flutter';
      try {
        deviceName = Platform.localHostname;
      } catch (e) {
        // Fallback si falla obtener hostname
      }
      _ultimoNombreDispositivo = deviceName;
      
      _socketService.requestPairing(deviceName);
      saveSettings(ip); // Guardar IP para futuro uso rápido
      
      // Pedir cola actual al PC por si ya hay una sesión activa
      Future.delayed(const Duration(milliseconds: 500), () {
        if (_status == ConnectionStatus.waitingForApproval || _status == ConnectionStatus.connected) {
           _socketService.getQueue();
           _syncSettings();
           _syncPlaybackSettingsToPC();
           _syncSuggestions();
        }
      });

    } catch (e) {
      print('Error en provider connect: $e');
      _status = ConnectionStatus.disconnected;
      notifyListeners();
    }
  }

  // Activar modo local (Este dispositivo)
  void enableLocalMode() {
    _isLocalMode = true;
    _status = ConnectionStatus.connected;
    _ip = 'local';
    
    // Inicializar el reproductor local
    _initLocalPlayer();
    
    notifyListeners();
    
    // Ir directo a la pantalla de musica
    navigatorKey.currentState?.pushReplacement(
      MaterialPageRoute(builder: (_) => const MusicScreen()),
    );
  }

  void _initLocalPlayer() {
    _localPlayerController = YoutubePlayerController(
      initialVideoId: '',
      flags: const YoutubePlayerFlags(
        autoPlay: true,
        mute: false,
        enableCaption: false,
        hideControls: true,
        hideThumbnail: true,
        forceHD: true,
      ),
    );
  }

  void actualizarProgresoDesdeLocal(double posicion, double duracion) {
    if (!_isLocalMode) return;
    
    _currentTime = posicion;
    _totalDuration = duracion;
     
    // Soporte para Mix DJ en modo local (Crossfade simulado y salto al final predeterminado)
    if (_mixMode && _queue.length > 1) {
       final restante = _totalDuration - _currentTime;
       if (restante <= _mixTransitionDuration && restante > 0 && _currentIndex < _queue.length - 1) {
           nextTrack();
       }
    }
    
    notifyListeners();
  }

  void pauseLocalPlayer() {
    _localPlayerController?.pause();
    _isPlayingMusic = false;
    notifyListeners();
  }

  void playLocalPlayer() {
    _localPlayerController?.play();
    _isPlayingMusic = true;
    notifyListeners();
  }
  
  void setPlayingState(bool isPlaying) {
    if (!_isLocalMode) return;
    _isPlayingMusic = isPlaying;
    notifyListeners();
  }

  void seekLocalPlayer(double seconds) {
    _localPlayerController?.seekTo(Duration(seconds: seconds.round()));
    _currentTime = seconds;
    notifyListeners();
  }

  // Desactivar modo local y volver a home
  void disableLocalMode() {
    _isLocalMode = false;
    _status = ConnectionStatus.disconnected;
    _queue.clear();
    _currentIndex = -1;
    _currentTrack = null;
    _isPlayingMusic = false;
    _currentTime = 0;
    _totalDuration = 0;
    notifyListeners();

    navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
      (Route<dynamic> route) => false,
    );
  }

  void _onDataReceived(dynamic data) {
    if (data['type'] == 'STATE_CHANGED') {
      _volume = (data['volume'] as num).toDouble();
      _isMuted = data['muted'];
      notifyListeners();
    } else if (data['type'] == 'PAIR_ACCEPTED') {
      _status = ConnectionStatus.connected;
      notifyListeners();
      
      // Ir directo a la pantalla de musica
      _syncPlaybackSettingsToPC();
      navigatorKey.currentState?.pushReplacement(
        MaterialPageRoute(builder: (_) => const MusicScreen()),
      );
    } else if (data['type'] == 'PAIR_REJECTED') {
      _status = ConnectionStatus.rejected;
      notifyListeners();
      _socketService.disconnect();
      Future.delayed(const Duration(seconds: 3), () {
        _status = ConnectionStatus.disconnected;
        notifyListeners();
      });
    } else if (data['type'] == 'MUSIC_PROGRESS') {
      _currentTime = (data['currentTime'] as num?)?.toDouble() ?? 0;
      _totalDuration = (data['duration'] as num?)?.toDouble() ?? 0;
      
      final String pcTitle = data['title'] ?? '';
      final String pcAuthor = data['author'] ?? '';
      final String pcThumbnail = data['thumbnail'] ?? '';
      
      // El PC NO manda videoId: lo extraemos siempre del thumbnail (formato: https://img.youtube.com/vi/VIDEOID/hqdefault.jpg)
      String pcVideoId = data['videoId'] ?? '';
      if (pcVideoId.isEmpty && pcThumbnail.isNotEmpty) {
        pcVideoId = RegExp(r'vi/([^/]+)/').firstMatch(pcThumbnail)?.group(1) ?? '';
      }

      // Si Mix DJ está activo, siempre actualizar con los datos del PC
      // Esto asegura que la UI se actualice cuando cambia la canción
      if (_mixMode || _currentTrack == null || _currentTrack!.videoId.isEmpty) {
        if (pcTitle.isNotEmpty) _currentVideoTitle = pcTitle;
        if (pcThumbnail.isNotEmpty) _currentVideoThumbnail = pcThumbnail;
        
        _currentTrack = TrackInfo(
          videoId: pcVideoId,
          title: _currentVideoTitle,
          author: pcAuthor.isNotEmpty ? pcAuthor : (_currentTrack?.author ?? ''),
          thumbnailUrl: _currentVideoThumbnail,
          url: pcVideoId.isNotEmpty ? 'https://www.youtube.com/watch?v=$pcVideoId' : '',
        );
      } else {
        // Comportamiento normal: solo actualizar si es el mismo video
        final bool esMismoVideo = _currentTrack != null && 
            _currentTrack!.videoId.isNotEmpty && 
            _currentTrack!.videoId == pcVideoId;
        
        if (esMismoVideo) {
          if (pcTitle.isNotEmpty) _currentVideoTitle = pcTitle;
          if (pcThumbnail.isNotEmpty) _currentVideoThumbnail = pcThumbnail;
          
          _currentTrack = TrackInfo(
            videoId: pcVideoId,
            title: _currentVideoTitle,
            author: pcAuthor.isNotEmpty ? pcAuthor : (_currentTrack?.author ?? ''),
            thumbnailUrl: _currentVideoThumbnail,
            url: pcVideoId.isNotEmpty ? 'https://www.youtube.com/watch?v=$pcVideoId' : '',
          );
        }
      }

      // Actualizar tiempo y duracion siempre
      _currentTime = (data['currentTime'] as num?)?.toDouble() ?? 0;
      _totalDuration = (data['duration'] as num?)?.toDouble() ?? 0;

      // Buscar letras si es nueva cancion y tenemos titulo
      if (pcTitle.isNotEmpty) {
        _fetchLyricsIfNeeded(_currentVideoTitle, pcAuthor);
      }

      // Usar el estado isPlaying que envia el PC
      if (data['isPlaying'] != null) {
        _isPlayingMusic = data['isPlaying'] as bool;
      }
      
      notifyListeners();
    } else if (data['type'] == 'MUSIC_ENDED') {
      _onTrackEnded();
    } else if (data['type'] == 'MUSIC_ERROR') {
      // Video no reproducible: remover de cola y saltar
      final errorVideoId = data['videoId'] as String?;
      if (errorVideoId != null && errorVideoId.isNotEmpty) {
        _queue.removeWhere((t) => t.url.contains(errorVideoId));
        // Ajustar indice si es necesario
        if (_currentIndex >= _queue.length) {
          _currentIndex = _queue.isEmpty ? -1 : _queue.length - 1;
        }
        _syncQueue();
      }
      notifyListeners();
    } else if (data['type'] == 'RESTORE_QUEUE') {
      // Restaurar cola desde el PC
      if (data['queue'] != null) {
        final List<dynamic> remoteQueue = data['queue'];
        _queue = remoteQueue.map((item) => TrackInfo(
          videoId: item['videoId'],
          title: item['title'],
          author: item['author'],
          thumbnailUrl: item['thumbnailUrl'],
          url: item['url'],
          duration: item['duration'] != null ? Duration(seconds: (item['duration'] as num).toInt()) : null,
        )).toList();
        
        // Solo restaurar indice si NO hay un track actual valido del PC
        // Esto evita que se sobrescriba la cancion que esta sonando
        if (_currentTrack == null && _queue.isNotEmpty) {
          _currentIndex = 0;
        }
        notifyListeners();
      }
    } else if (data['type'] == 'FORCE_DISCONNECT') {
      // El PC nos desconecto intencionalmente
      _socketService.disconnect();
      _status = ConnectionStatus.disconnected;
      _queue.clear();
      _currentIndex = -1;
      _currentTrack = null;
      _isPlayingMusic = false;
      notifyListeners();

      navigatorKey.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const HomeScreen()),
        (Route<dynamic> route) => false,
      );
    }
  }

  // Solicitar estado actual al PC (llamar al abrir PlayerScreen)
  void solicitarEstadoActual() {
    if (isConnected) {
      _socketService.requestCurrentState();
      _socketService.getQueue();
    }
  }

  // --- Utilidad de Auto-reconexión ---
  void _executeWhenConnected(void Function() action) async {
    if (isConnected) {
      action();
      return;
    }
    if (_ip.isNotEmpty) {
      debugPrint('Auto-reconectando pacíficamente a $_ip para ejecutar acción...');
      try {
        await connect(_ip);
        // Esperamos brevemente para recibir PAIR_ACCEPTED
        await Future.delayed(const Duration(milliseconds: 800));
        if (isConnected) {
          action();
        }
      } catch (e) {
        debugPrint('Fallo al auto-reconectar: $e');
      }
    }
  }

  void setVolume(double value) {
    _volume = value;
    notifyListeners();
    _executeWhenConnected(() => _socketService.setVolume(value.toInt()));
  }

  void toggleMute() {
    _isMuted = !_isMuted;
    notifyListeners();
    _executeWhenConnected(() => _socketService.toggleMute());
  }

  // --- Settings de Reproduccion ---
  void setAudioQuality(int quality) {
    _audioQuality = quality;
    notifyListeners();
    _guardarSettings();
    _syncPlaybackSettingsToPC();
  }

  void setEqualizerPreset(String preset) {
    if (_equalizerPresets.containsKey(preset)) {
      _equalizerPreset = preset;
      _equalizerBands = List.from(_equalizerPresets[preset]!);
      notifyListeners();
      _guardarSettings();
      _syncPlaybackSettingsToPC();
    }
  }

  void setEqualizerBand(int bandIndex, double value) {
    if (bandIndex >= 0 && bandIndex < _equalizerBands.length) {
      _equalizerBands[bandIndex] = value;
      _equalizerPreset = 'Personalizado';
      notifyListeners();
      _guardarSettings();
      _syncPlaybackSettingsToPC();
    }
  }

  void setSkipSilence(bool value) {
    _skipSilence = value;
    notifyListeners();
    _guardarSettings();
    _syncPlaybackSettingsToPC();
  }

  void setMixMode(bool value) {
    _mixMode = value;
    notifyListeners();
    _guardarSettings();
    _syncPlaybackSettingsToPC();
  }

  void setMixTransitionDuration(int seconds) {
    _mixTransitionDuration = seconds.clamp(3, 15);
    notifyListeners();
    _guardarSettings();
    _syncPlaybackSettingsToPC();
  }

  void _syncPlaybackSettingsToPC() {
    if (isConnected) {
      _socketService.syncPlaybackSettings(
        audioQuality: _audioQuality,
        skipSilence: _skipSilence,
        mixMode: _mixMode,
        mixTransitionDuration: _mixTransitionDuration,
        equalizerBands: _equalizerBands,
      );
    }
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
      await _cargarLikedVideos();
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
      
      final results = <Video>[];
      for (final item in searchList.take(30)) {
        if (item is Video) {
          results.add(item);
        }
      }
      
      // Filtrar por videos que parecen ser música (título contiene palabras comunes de música)
      final musicaKeywords = ['music', 'song', 'official', 'audio', 'lyrics', 'live', 'concert', 'playlist', 'álbum', 'album'];
      final filtered = results.where((v) {
        final titleLower = v.title.toLowerCase();
        // Aceptar si tiene keywords de música O si la duración es menor a 20 minutos (no son videos largos)
        final tieneKeywordMusica = musicaKeywords.any((k) => titleLower.contains(k));
        final duracionMinutos = v.duration?.inMinutes ?? 0;
        return tieneKeywordMusica || duracionMinutos < 20;
      }).take(15).toList();
      
      return filtered;
    } catch (e) {
      print('Error buscando videos: $e');
      return [];
    }
  }

  // Buscar playlists
  Future<List<Playlist>> searchPlaylists(String query) async {
    try {
      final searchList = await _yt.search.searchContent(query, filter: TypeFilters.playlist);
      // searchContent con filtro playlist devuelve SearchPlaylist, que hereda de Playlist?
      // No, devuelve SearchResult. Hay que filtrar/castear.
      // Pero mejor, usemos search.search(query) y filtremos manualmente si searchContent es complicado,
      // Aunque searchContent es lo correcto.
      // Re-verificando youtube_explode_dart:
      // search.searchContent devuelve un Stream/List de BaseSearchContent.
      // Los items pueden ser SearchVideo, SearchPlaylist, SearchChannel.
      
      final results = <Playlist>[];
      for (final item in searchList) {
        if (item is SearchPlaylist) {
           results.add(Playlist(
             item.id.value,
             item.title,
             '${item.videoCount} videos', // SearchPlaylist no tiene author, usamos conteo
             item.thumbnails.isNotEmpty ? item.thumbnails.last.url.toString() : '',
           ));
        }
      }
      return results.take(15).toList();
    } catch (e) {
      print('Error buscando playlists: $e');
      return [];
    }
  }

  // Obtener videos de una playlist
  Future<List<TrackInfo>> getPlaylistVideos(String playlistId) async {
    try {
      final videos = <TrackInfo>[];
      await for (final video in _yt.playlists.getVideos(playlistId).take(50)) {
        videos.add(TrackInfo.desdeVideo(
          videoId: video.id.value,
          title: video.title,
          author: video.author,
          thumbnailUrl: video.thumbnails.mediumResUrl,
        ));
      }
      return videos;
    } catch (e) {
      print('Error cargando playlist: $e');
      return [];
    }
  }

  // Agregar lista a cola
  void addPlaylistToQueue(List<TrackInfo> tracks) {
    if (tracks.isEmpty) return;
    for (final t in tracks) {
       // Asegurar nueva instancia
       _queue.add(TrackInfo(
          videoId: t.videoId,
          title: t.title,
          author: t.author,
          thumbnailUrl: t.thumbnailUrl,
          url: t.url,
          duration: t.duration
       ));
    }
    _syncQueue(); // Sincronizar
    notifyListeners();
  }

  // Reemplazar cola con playlist y reproducir
  void playPlaylist(List<TrackInfo> tracks) {
    if (tracks.isEmpty) return;
    _queue.clear();
    _currentIndex = -1;
    _currentTrack = null;
    addPlaylistToQueue(tracks);
    if (_queue.isNotEmpty) {
      playTrack(_queue.first);
    }
    _syncQueue(); // Sincronizar
  }

  // Reproducir un track especifico
  void playTrack(TrackInfo track, {bool addToQueueIfPlaying = false}) {
    // Toleramos si no está conectado, actualizamos estado local primero.
    if (addToQueueIfPlaying && _isPlayingMusic) {
      _queue.add(track);
      _syncQueue(); // Sincronizar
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
    
    // Agregar al historial
    _agregarAlHistorial(track);
    
    // Reproducir en modo local
    debugPrint('[AudioProvider] playTrack: _isLocalMode = $_isLocalMode');
    if (_isLocalMode) {
      debugPrint('[AudioProvider] playTrack: Modo local - cargando video y background');
      _localPlayerController?.load(track.videoId);
      // Reproducir en segundo plano si está activo
      _playInBackground(track);
    }
    
    _syncQueue(); // Sincronizar cambios en cola (si se agregó)
    notifyListeners();
    if (!_isLocalMode) {
      _executeWhenConnected(() => _socketService.playMusic(track.url));
    }
    // Buscar letras para este track
    _fetchLyricsIfNeeded(track.title, track.author);
    // Buscar sugeridas basadas en el track actual
    _buscarSugeridas(track);
    // Consultar valoracion del video
    _consultarValoracion(track.videoId);
    // Asegurar buffer para modo autonomo PC
    _ensureQueueBuffer();
  }
  
  // Reproducir en segundo plano (notificación)
  Future<void> _playInBackground(TrackInfo track) async {
    debugPrint('[BackgroundAudio] === INICIANDO ===');
    debugPrint('[BackgroundAudio] _audioHandler es null: ${_audioHandler == null}');
    debugPrint('[BackgroundAudio] track: ${track.title}');
    
    if (_audioHandler != null && _audioHandler is AudioPlayerHandler) {
      debugPrint('[BackgroundAudio] Es AudioPlayerHandler, continuando...');
      final playerHandler = _audioHandler as AudioPlayerHandler;
      
      // Obtener URL de audio usando YouTubeExplode
      try {
        debugPrint('[BackgroundAudio] Obteniendo manifest para: ${track.videoId}');
        final yt = YoutubeExplode();
        final manifest = await yt.videos.streamsClient.getManifest(track.videoId);
        debugPrint('[BackgroundAudio] Manifest: audioOnly=${manifest.audioOnly.length}, muxed=${manifest.muxed.length}');
        
        final audioStream = manifest.audioOnly.firstOrNull;
        
        if (audioStream != null) {
          debugPrint('[BackgroundAudio] Reproduciendo audio...');
          await playerHandler.playTrack(track, audioStream.url.toString());
          await playerHandler.setVolume(_volume / 100);
          _isBackgroundAudioActive = true;
          notifyListeners();
          debugPrint('[BackgroundAudio] === ÉXITO ===');
        } else {
          debugPrint('[BackgroundAudio] No se encontró stream de audio');
        }
        
        yt.close();
      } catch (e) {
        debugPrint('[BackgroundAudio] ERROR: $e');
      }
    } else {
      debugPrint('[BackgroundAudio] ERROR: audioHandler no disponible');
    }
  }
  
  // Pausar reproducción en segundo plano
  Future<void> pauseBackgroundAudio() async {
    if (_audioHandler != null) {
      await _audioHandler!.pause();
      _isPlayingMusic = false;
      notifyListeners();
    }
  }
  
  // Reanudar reproducción en segundo plano
  Future<void> resumeBackgroundAudio() async {
    if (_audioHandler != null) {
      await _audioHandler!.play();
      _isPlayingMusic = true;
      notifyListeners();
    }
  }
  
  // Detener reproducción en segundo plano
  Future<void> stopBackgroundAudio() async {
    if (_audioHandler != null) {
      await _audioHandler!.stop();
      _isBackgroundAudioActive = false;
      _isPlayingMusic = false;
      notifyListeners();
    }
  }

  // --- Interno: Letras ---
  Future<void> _fetchLyricsIfNeeded(String title, String author) async {
    final key = '$title-$author';
    if (_lastLyricsKey == key) return; // Ya buscamos para esta cancion
    _lastLyricsKey = key;
    
    _isLoadingLyrics = true;
    _currentLyrics = null;
    notifyListeners();
    
    final durationToUse = _totalDuration > 0 ? _totalDuration.toInt() : (_currentTrack?.duration?.inSeconds ?? 0);
    _currentLyrics = await LyricsService.fetchLyrics(title, author, durationSecs: durationToUse);
    _isLoadingLyrics = false;
    notifyListeners();
  }

  // Mantener compatibilidad con llamadas existentes
  void playMusic(String videoUrl) {
    _isPlayingMusic = true;
    _currentTime = 0;
    _totalDuration = 0;
    notifyListeners();
    if (_isLocalMode && _currentTrack != null) {
      _localPlayerController?.load(_currentTrack!.videoId);
    } else {
      _executeWhenConnected(() => _socketService.playMusic(videoUrl));
    }
  }

  void pauseMusic() {
    _isPlayingMusic = false;
    notifyListeners();
    if (_isLocalMode) {
      pauseLocalPlayer();
    } else {
      _executeWhenConnected(() => _socketService.pauseMusic());
    }
  }

  // Alternar play/pause
  void togglePlayPause() {
    if (_isPlayingMusic) {
      // Esta reproduciendo: pausar
      pauseMusic();
    } else {
      // Esta en pausa: reanudar
      // Solo enviar play si hay un track con URL valida
      if (_currentTrack != null && _currentTrack!.url.isNotEmpty) {
        _isPlayingMusic = true;
        notifyListeners();
        
        if (_isLocalMode) {
          playLocalPlayer();
        } else {
          // Incluir tiempo actual en la URL para reanudar desde donde estaba
          String urlConTiempo = _currentTrack!.url;
          if (_currentTime > 0) {
            urlConTiempo = '${_currentTrack!.url}#t=${_currentTime.round()}';
          }
          _socketService.playMusic(urlConTiempo);
        }
      } else if (isConnected && !_isLocalMode) {
        // Si no hay track local pero hay conexion, pedir estado al PC
        _socketService.requestCurrentState();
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
      _syncQueue(); // Sincronizar: se movió sugerida a cola
      playTrack(sugerida);
    }
    _ensureQueueBuffer(); // Verificar si necesitamos mas buffer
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
    _currentTime = seconds;
    notifyListeners();
    if (_isLocalMode) {
      seekLocalPlayer(seconds);
    } else {
      _executeWhenConnected(() => _socketService.seekTo(seconds));
    }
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
    _syncSettings();
  }

  // Agregar a la cola
  void addToQueue(TrackInfo track) {
    // Para evitar conflictos de llaves en la UI (ObjectKey), 
    // aseguramos que sea una nueva instancia aunque tenga los mismos datos.
    final nuevaInstancia = TrackInfo(
      videoId: track.videoId,
      title: track.title,
      author: track.author,
      thumbnailUrl: track.thumbnailUrl,
      url: track.url,
      duration: track.duration,
    );
    _queue.add(nuevaInstancia);
    _syncQueue(); // Sincronizar
    notifyListeners();
  }

  // Eliminar de la cola
  void removeFromQueue(int index) {
    if (index < 0 || index >= _queue.length) return;
    // final trackToRemove = _queue[index]; // No usado
    _queue.removeAt(index);
    
    // Si eliminamos la actual
    if (index == _currentIndex) {
        if (_isPlayingMusic && _queue.isNotEmpty) {
           if (index < _queue.length) {
              playTrack(_queue[index]); 
           } else {
              // Era la ultima
              _socketService.pauseMusic(); // Usar pauseMusic ya que stopMusic no existe
              _isPlayingMusic = false;
              _currentIndex = -1;
              _currentTrack = null;
           }
        } else {
             _currentIndex = -1;
             _currentTrack = null;
        }
    } else if (index < _currentIndex) {
      _currentIndex--;
    }
    _syncQueue(); // Sincronizar
    notifyListeners();
    _ensureQueueBuffer();
  }

  // Reordenar cola
  void reorderQueue(int oldIndex, int newIndex) {
    if (oldIndex < newIndex) {
      newIndex -= 1;
    }
    final TrackInfo item = _queue.removeAt(oldIndex);
    _queue.insert(newIndex, item);

    // Actualizar currentIndex si es necesario
    if (_currentIndex == oldIndex) {
      _currentIndex = newIndex;
    } else if (oldIndex < _currentIndex && newIndex >= _currentIndex) {
      _currentIndex--;
    } else if (oldIndex > _currentIndex && newIndex <= _currentIndex) {
      _currentIndex++;
    }
    _syncQueue(); // Sincronizar
    notifyListeners();
  }

  // Recargar sugerencias manualmente (Aleatorio)
  Future<void> recargarSugeridas() async {
    if (_currentTrack != null) {
      await _buscarSugeridas(_currentTrack!, forceRefresh: true);
    } else if (_queue.isNotEmpty) {
      await _buscarSugeridas(_queue.last, forceRefresh: true);
    }
  }

  // Cuando termina una cancion
  void _onTrackEnded() {
    // Si el modo Mix está activo, verificar si la cola tiene más canciones
    if (_mixMode) {
      // Verificar si hay siguiente canción en la cola local
      final haySiguiente = _currentIndex < _queue.length - 1;
      
      // Si NO hay siguiente canción en la cola pero autoplaySugeridas está activo,
      // agregar las sugeridas a la cola para continuar la reproducción
      if (!haySiguiente && _autoplaySugeridas && _suggestedTracks.isNotEmpty) {
        // Agregar sugeridas a la cola
        for (final track in _suggestedTracks) {
          _queue.add(track);
        }
        _currentIndex = 0;
        notifyListeners();
        _syncQueue();
        // El PC continuará con la reproducción automáticamente
      }
      // Si hay siguiente canción o no hay sugeridas, el PC maneja la transición
      return;
    }
    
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


  
  // Alternar autoplay sugeridas
  void toggleAutoplaySugeridas() {
    _autoplaySugeridas = !_autoplaySugeridas;
    notifyListeners();
    _syncSettings();
  }

  // Obtener las canciones más escuchadas (top 10)
  List<TrackInfo> _getMasEscuchadas() {
    final sorted = _historialReproducciones.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    
    return sorted.take(10).map((e) {
      // Buscar en recientes o cola para obtener info completa
      final enRecientes = _recientes.where((t) => t.videoId == e.key).firstOrNull;
      final enCola = _queue.where((t) => t.videoId == e.key).firstOrNull;
      final track = enRecientes ?? enCola;
      if (track != null) return track;
      // Si no se encuentra, crear con info básica
      return TrackInfo(
        videoId: e.key,
        title: 'Unknown',
        author: 'Unknown',
        thumbnailUrl: '',
        url: '',
      );
    }).where((t) => t.title != 'Unknown').toList();
  }

  // Agregar al historial de reproducciones
  void _agregarAlHistorial(TrackInfo track) {
    // Agregar a recientes (máximo 20)
    _recientes.removeWhere((t) => t.videoId == track.videoId);
    _recientes.insert(0, track);
    if (_recientes.length > 20) {
      _recientes.removeLast();
    }
    
    // Incrementar conteo de reproducciones
    _historialReproducciones[track.videoId] = 
        (_historialReproducciones[track.videoId] ?? 0) + 1;
    
    _guardarHistorial();
    notifyListeners();
  }

  // Guardar historial en SharedPreferences
  Future<void> _guardarHistorial() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Guardar recientes como lista de videoIds
      final recientesIds = _recientes.map((t) => '${t.videoId}|${t.title}|${t.author}|${t.thumbnailUrl}').toList();
      await prefs.setStringList('historial_recientes', recientesIds);
      
      // Guardar conteo de reproducciones
      final entradas = _historialReproducciones.entries.map((e) => '${e.key}:${e.value}').toList();
      await prefs.setStringList('historial_conteo', entradas);
    } catch (e) {
      debugPrint('Error guardando historial: $e');
    }
  }

  // Cargar historial desde SharedPreferences
  Future<void> _cargarHistorial() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Cargar recientes
      final recientesStrings = prefs.getStringList('historial_recientes') ?? [];
      _recientes = recientesStrings.map((s) {
        final parts = s.split('|');
        if (parts.length >= 4) {
          return TrackInfo(
            videoId: parts[0],
            title: parts[1],
            author: parts[2],
            thumbnailUrl: parts[3],
            url: 'https://www.youtube.com/watch?v=${parts[0]}',
          );
        }
        return null;
      }).whereType<TrackInfo>().toList();
      
      // Cargar conteo
      final conteoStrings = prefs.getStringList('historial_conteo') ?? [];
      _historialReproducciones = {};
      for (final s in conteoStrings) {
        final parts = s.split(':');
        if (parts.length == 2) {
          _historialReproducciones[parts[0]] = int.tryParse(parts[1]) ?? 0;
        }
      }
    } catch (e) {
      debugPrint('Error cargando historial: $e');
    }
  }

  // Cargar videos gustados desde YouTube
  Future<void> _cargarLikedVideos() async {
    if (!_isLoggedIn) return;
    try {
      _likedVideos = await _youtubeService.getLikedVideos();
      notifyListeners();
    } catch (e) {
      debugPrint('Error cargando videos gustados: $e');
    }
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
  // forceRefresh: si es true, intenta buscar algo diferente (ej. shuffle o mix)
  Future<void> _buscarSugeridas(TrackInfo track, {bool forceRefresh = false}) async {
    _fetchingSugeridas = true;
    notifyListeners();
    try {
      final nuevasSugeridas = <TrackInfo>[];
      
      // Filtrar música del título
      bool esMusica(String titulo) {
        final musicaKeywords = ['music', 'song', 'official', 'audio', 'lyrics', 'live', 'concert', 'álbum', 'album', 'remix', 'cover'];
        final titleLower = titulo.toLowerCase();
        return musicaKeywords.any((k) => titleLower.contains(k));
      }
      
      // Estrategia 1: Videos Relacionados (ya suelen ser música)
      try {
           // Necesitamos un objeto Video, intentamos obtenerlo primero
           var video = await _yt.videos.get(VideoId(track.videoId));
           final relatedVideos = await _yt.videos.getRelatedVideos(video);
           
           var listaRelacionados = relatedVideos?.toList() ?? [];
           if (forceRefresh) listaRelacionados.shuffle();

           for (final v in listaRelacionados.take(15)) {
              if (!_esDuplicado(v.id.value) && esMusica(v.title)) {
                 nuevasSugeridas.add(TrackInfo.desdeVideo(
                    videoId: v.id.value,
                    title: v.title,
                    author: v.author,
                    thumbnailUrl: v.thumbnails.mediumResUrl,
                 ));
              }
           }
      } catch (e) {
         debugPrint('Error obteniendo relacionados: $e');
      }

      // Estrategia 2: Basado en la cola actual (si hay más de una canción)
      if (nuevasSugeridas.length < 5 && _queue.length > 1) {
        // Obtener artistas de la cola (excluyendo la canción actual)
        final artistasCola = _queue
            .where((t) => t.videoId != track.videoId)
            .map((t) => t.author)
            .where((a) => a.isNotEmpty)
            .toSet()
            .take(3);
        
        for (final artista in artistasCola) {
          try {
            final searchList = await _yt.search.search('$artista music');
            for (final v in searchList.take(8)) {
              if (v is Video && !_esDuplicado(v.id.value) && esMusica(v.title)) {
                nuevasSugeridas.add(TrackInfo.desdeVideo(
                  videoId: v.id.value,
                  title: v.title,
                  author: v.author,
                  thumbnailUrl: v.thumbnails.mediumResUrl,
                ));
              }
            }
          } catch (e) {
            debugPrint('Error buscando por artista de cola: $e');
          }
        }
      }

      // Estrategia 3: Si no hay suficientes, buscar "Mix" o "Radio"
      if (nuevasSugeridas.length < 5) {
         final tituloLimpio = track.title.replaceAll(RegExp(r'[^\w\s]'), '').trim();
         String query = forceRefresh 
            ? 'Mix ${track.author}' 
            : '${tituloLimpio} ${track.author} music';
         
         if (nuevasSugeridas.isEmpty && forceRefresh) {
             query = 'Songs similar to ${track.author} music';
         }

         final searchList = await _yt.search.search(query);
         for (final video in searchList.take(15)) {
            if (video is Video && !_esDuplicado(video.id.value) && esMusica(video.title)) {
               nuevasSugeridas.add(TrackInfo.desdeVideo(
                  videoId: video.id.value,
                  title: video.title,
                  author: video.author,
                  thumbnailUrl: video.thumbnails.mediumResUrl,
               ));
            }
         }
      }

      if (forceRefresh) {
          nuevasSugeridas.shuffle();
      }

      _suggestedTracks = nuevasSugeridas.take(15).toList();

    } catch (e) {
      debugPrint('Error buscando sugeridas: $e');
    }
    _fetchingSugeridas = false;
    _syncSuggestions(); // Sincronizar sugerencias con PC
    notifyListeners();
  }

  bool _esDuplicado(String videoId) {
     final enCola = _queue.any((t) => t.videoId == videoId);
     final enSugeridas = _suggestedTracks.any((t) => t.videoId == videoId);
     final esActual = _currentTrack?.videoId == videoId;
     return enCola || enSugeridas || esActual;
  }

  @override
  void dispose() {
    _yt.close();
    _socketService.disconnect();
    _localPlayerController?.dispose();
    super.dispose();
  }

  // Sincronizar ajustes con PC
  void _syncSettings() {
    _executeWhenConnected(() {
      _socketService.syncSettings(
        _repeatMode.toString().split('.').last, // 'off', 'list', 'single'
        _autoplaySugeridas
      );
    });
  }

  // Sincronizar lista de sugerencias con PC
  void _syncSuggestions() {
    _executeWhenConnected(() {
      final List<Map<String, dynamic>> suggestionsData = _suggestedTracks.map((t) => {
        'videoId': t.videoId,
        'title': t.title,
        'author': t.author,
        'thumbnailUrl': t.thumbnailUrl,
        'duration': t.duration,
        'url': t.url
      }).toList();
      
      _socketService.syncSuggestions(suggestionsData);
    });
  }

  // Asegurar que haya suficientes sugerencias disponibles (buffer de sugerencias)
  // YA NO agrega a la cola principal.
  Future<void> _ensureQueueBuffer() async {
    // Si no esta conectado o no hay autoplay, no forzamos buffer
    if (!_autoplaySugeridas || _fetchingSugeridas) return;
    
    // Si tenemos pocas sugerencias (menos de 5), buscar mas base a la ultima de la cola o actual
    if (_suggestedTracks.length < 5) {
        TrackInfo? seed;
        if (_queue.isNotEmpty) seed = _queue.last;
        else seed = _currentTrack;
        
        if (seed != null) {
           await _buscarSugeridas(seed);
        }
    }
  }

  // Sincronizar cola con PC
  void _syncQueue() {
    _executeWhenConnected(() {
      // Convertir TrackInfo a Map
      final queueData = _queue.map((t) => {
        'videoId': t.videoId,
        'title': t.title,
        'author': t.author,
        'thumbnailUrl': t.thumbnailUrl,
        'url': t.url,
        'duration': t.duration,
      }).toList();
      
      _socketService.syncQueue(queueData);
    });
  }

  // Guardar IP en preferencias
  Future<void> saveSettings(String ip) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('last_ip', ip);
  }
}
