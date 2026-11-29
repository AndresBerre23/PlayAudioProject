import 'dart:async';
import 'dart:math';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import '../models/track_info.dart';
import '../services/discovery_service.dart';
import '../services/socket_service.dart';
import '../services/youtube_service.dart';
import '../services/lyrics_service.dart';
import '../services/youtube_audio_handler.dart';
import '../services/sistema_service.dart';
import '../main.dart';
import '../screens/home_screen.dart';
import '../screens/music_screen.dart';

class Playlist {
  final String id;
  final String title;
  final String author;
  final String thumbnailUrl;

  Playlist(this.id, this.title, this.author, this.thumbnailUrl);
}

enum ConnectionStatus {
  disconnected,
  searching,
  connecting,
  waitingForApproval,
  connected,
  rejected,
  localMode
}

enum RepeatMode { off, list, single }

class AudioProvider with ChangeNotifier {
  final SocketService _socketService = SocketService();
  final DiscoveryService _discoveryService = DiscoveryService();

  double _volume = 50;
  bool _isMuted = false;
  ConnectionStatus _status = ConnectionStatus.disconnected;
  String _ip = '';
  int _port = kPcDefaultPort;

  List<Device> _foundDevices = [];
  StreamSubscription? _discoverySubscription;
  Timer? _discoveryTimer;

  final YouTubeService _youtubeService = YouTubeService();
  bool _isLoggedIn = false;
  String _userName = '';
  String _userAvatar = '';
  List<Map<String, String>> _recommendedVideos = [];

  List<TrackInfo> _queue = [];
  int _currentIndex = -1;
  TrackInfo? _currentTrack;
  TrackInfo? _lastTrack;
  RepeatMode _repeatMode = RepeatMode.off;
  double _currentTime = 0;
  double _totalDuration = 0;
  String _currentVideoTitle = '';
  String _currentVideoThumbnail = '';

  bool _isLocalMode = false;
  bool get isLocalMode => _isLocalMode;
  VoidCallback? _onExpandPlayer;
  void setExpandPlayerCallback(VoidCallback? callback) {
    _onExpandPlayer = callback;
  }

  void expandPlayer() {
    _onExpandPlayer?.call();
  }

  bool _videoFondoActivo = false;
  bool get videoFondoActivo => _videoFondoActivo;

  /// Muestra u oculta el video detrás del reproductor expandido. Es solo
  /// decoración: el sonido sale siempre del mismo motor.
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
    _videoFondoActivo = prefs.getBool('videoFondoActivo') ?? false;
  }

  /// Motor del modo local (reproductor oficial de YouTube + audio_service).
  YoutubeAudioHandler? _audioHandler;
  YoutubeAudioHandler? get audioHandler => _audioHandler;
  StreamSubscription? _estadoHandlerSub;
  StreamSubscription? _progresoHandlerSub;
  int _erroresSeguidos = 0;

  bool _autoplaySugeridas = true;
  List<TrackInfo> _suggestedTracks = [];
  bool _fetchingSugeridas = false;

  Map<String, int> _historialReproducciones = {};
  List<TrackInfo> _recientes = [];
  List<Map<String, String>> _likedVideos = [];

  List<LrcLine>? _currentLyrics;
  bool _isLoadingLyrics = false;
  String _lastLyricsKey = '';

  int _audioQuality = 1;
  List<double> _equalizerBands = List.filled(10, 0.0);
  String _equalizerPreset = 'Personalizado';
  bool _skipSilence = false;
  bool _mixMode = false;
  int _mixTransitionDuration = 5;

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

  String _valoracionActual = 'none';
  double get volume => _volume;
  bool get isMuted => _isMuted;
  bool get isConnected => _status == ConnectionStatus.connected;
  ConnectionStatus get status => _status;
  List<Device> get foundDevices => _foundDevices;
  String get ip => _ip;

  bool get isLoggedIn => _isLoggedIn;
  String get userName => _userName;
  String get userAvatar => _userAvatar;
  List<Map<String, String>> get recommendedVideos => _recommendedVideos;

  List<TrackInfo> get queue => _queue;
  int get currentIndex => _currentIndex;
  TrackInfo? get currentTrack => _currentTrack;
  TrackInfo? get lastTrack => _lastTrack;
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

  int get audioQuality => _audioQuality;
  List<double> get equalizerBands => _equalizerBands;
  String get equalizerPreset => _equalizerPreset;
  bool get skipSilence => _skipSilence;
  bool get mixMode => _mixMode;
  int get mixTransitionDuration => _mixTransitionDuration;
  Map<String, List<double>> get equalizerPresets => _equalizerPresets;

  AudioProvider({YoutubeAudioHandler? audioHandler}) {
    if (audioHandler != null) {
      _audioHandler = audioHandler;
      _setupAudioHandlerCallbacks();
    }

    _socketService.onDataCallback = _onDataReceived;
    _socketService.onConnectionChange = (connected, isIntentional) {
      if (connected && _status != ConnectionStatus.connected) {
        _status = ConnectionStatus.connecting;
        notifyListeners();
        // Un solo PAIR_REQUEST por conexión, con el id persistente (BUG-10)
        _socketService.requestPairing(_deviceId, _ultimoNombreDispositivo,
            token: _tokenPc, codigo: _codigoPendiente);
        Future.delayed(const Duration(milliseconds: 500), () {
          if (_socketService.isConnected) {
            // Pedir cola + sugeridas a la PC (nueva API centralizada)
            _socketService.getQueueAndSuggestions();
            _socketService.requestCurrentState();
            // Los ajustes no se envían: la PC es la fuente de verdad y los manda
            // con SYNC_ALL_SETTINGS al aceptar el emparejamiento (BUG-12).
          }
        });
      } else if (!connected && _status == ConnectionStatus.connected) {
        if (_isLocalMode) return; // se soltó la PC para seguir en el teléfono
        if (isIntentional) {
          _status = ConnectionStatus.disconnected;
          notifyListeners();
          navigatorKey.currentState?.pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const HomeScreen()),
            (Route<dynamic> route) => false,
          );
        } else {
          _status = ConnectionStatus.connecting;
          notifyListeners();
        }
      }
    };
    _init();
  }

  /// Identidad del teléfono para emparejar: id aleatorio guardado una vez y el
  /// modelo como nombre legible (antes era Platform.localHostname, que en
  /// Android suele ser "localhost" para todos los teléfonos, BUG-10).
  String _ultimoNombreDispositivo = 'Teléfono';
  String _deviceId = '';
  /// Token que entrega la PC al confiar en este teléfono (FEAT-04).
  String? _tokenPc;
  /// Código del QR escaneado, para el próximo PAIR_REQUEST.
  String? _codigoPendiente;

  Future<void> _cargarIdentidad() async {
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString('device_id');
    if (id == null || id.isEmpty) {
      final azar = Random.secure();
      id = List.generate(16, (_) => azar.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
      await prefs.setString('device_id', id);
    }
    _deviceId = id;
    _tokenPc = prefs.getString('token_pc');
    _ultimoNombreDispositivo = await SistemaService.modeloDispositivo();
  }

  Future<void> _init() async {
    await _cargarIdentidad();
    await _cargarSettings();
    await _cargarVideoFondoPreference();
    await _cargarHistorial();
    tryRestoreSession();
    _checkAutoConnect();
  }

  @override
  void dispose() {
    _estadoHandlerSub?.cancel();
    _progresoHandlerSub?.cancel();
    _yt.close();
    _socketService.disconnect();
    super.dispose();
  }

  // =======================================================
  // MODO LOCAL: el YoutubeAudioHandler es la única fuente de sonido y la UI
  // solo refleja su estado (BUG-02, BUG-04). Ya no hay cambio de motor al
  // minimizar: el mismo reproductor sigue sonando en segundo plano.
  // =======================================================

  void _setupAudioHandlerCallbacks() {
    final handler = _audioHandler;
    if (handler == null) return;
    handler.setCallbacks(
      onNext: () => nextTrack(),
      onPrevious: () => previousTrack(),
      onCompleted: _onTrackEnded,
      onError: _onErrorReproduccionLocal,
    );
    _estadoHandlerSub = handler.playbackState.listen((estado) {
      if (!_isLocalMode || estado.playing == _isPlayingMusic) return;
      _isPlayingMusic = estado.playing;
      notifyListeners();
    });
    // Notificación del modo remoto (FEAT-02): sus botones controlan la PC
    handler.setRemoteCallback((accion, segundos) {
      if (_isLocalMode || !isConnected) return;
      switch (accion) {
        case 'play':
          _isPlayingMusic = true;
          _socketService.resumeRemote();
          notifyListeners();
        case 'pause':
          pauseMusic();
        case 'next':
          nextTrack();
        case 'previous':
          previousTrack();
        case 'seek':
          if (segundos != null) seekTo(segundos);
      }
    });
    _progresoHandlerSub = handler.progreso.listen((p) {
      if (!_isLocalMode) return;
      final (tiempo, duracion) = p;
      if (tiempo >= 3) _erroresSeguidos = 0; // la canción arrancó bien
      _currentTime = tiempo;
      if (duracion > 0) _totalDuration = duracion;
      notifyListeners();
    });
  }

  /// Video que no se puede reproducir (no permite incrustarse, no existe...):
  /// se salta al siguiente. Tras 3 errores seguidos se pausa, para no recorrer
  /// toda la cola si el problema es la red.
  void _onErrorReproduccionLocal(String videoId, int codigo) {
    if (!_isLocalMode) return;
    _erroresSeguidos++;
    debugPrint('[Local] Error $codigo con $videoId (seguidos: $_erroresSeguidos)');
    if (_erroresSeguidos >= 3) {
      _erroresSeguidos = 0;
      _audioHandler?.pause();
      return;
    }
    _avanzarOPausar();
  }

  /// Pasa a la siguiente canción; si no hay ninguna, pausa el motor (que
  /// seguía marcado como "sonando" mientras se decidía).
  void _avanzarOPausar() {
    final antes = _currentTrack?.videoId;
    nextTrack();
    if (_isLocalMode && _currentTrack?.videoId == antes && _repeatMode != RepeatMode.single) {
      _audioHandler?.pause();
    }
  }

  Future<void> _cargarSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _audioQuality = prefs.getInt('audioQuality') ?? 1;
      _skipSilence = prefs.getBool('skipSilence') ?? false;
      _mixMode = prefs.getBool('mixMode') ?? false;
      _mixTransitionDuration = prefs.getInt('mixTransitionDuration') ?? 5;
      _equalizerPreset = prefs.getString('equalizerPreset') ?? 'Normal';
      _equalizerBands = List<double>.from(
          prefs
                  .getStringList('equalizerBands')
                  ?.map((e) => double.tryParse(e) ?? 0.0) ??
              _equalizerPresets[_equalizerPreset] ??
              List.filled(10, 0.0));
    } catch (e) {
      debugPrint('Error cargando settings: $e');
    }
    
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastTrackJson = prefs.getString('lastTrackInfo');
      if (lastTrackJson != null && lastTrackJson.isNotEmpty) {
        final Map<String, dynamic> trackMap = jsonDecode(lastTrackJson);
        _lastTrack = TrackInfo(
          videoId: trackMap['videoId'] ?? '',
          title: trackMap['title'] ?? 'Sin título',
          author: trackMap['author'] ?? '',
          thumbnailUrl: trackMap['thumbnailUrl'] ?? '',
          url: trackMap['url'] ?? '',
        );
      }
    } catch (e) {
      debugPrint('Error cargando lastTrackInfo: $e');
    }
  }

  Future<void> _guardarSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('audioQuality', _audioQuality);
      await prefs.setBool('skipSilence', _skipSilence);
      await prefs.setBool('mixMode', _mixMode);
      await prefs.setInt('mixTransitionDuration', _mixTransitionDuration);
      await prefs.setString('equalizerPreset', _equalizerPreset);
      await prefs.setStringList(
          'equalizerBands', _equalizerBands.map((e) => e.toString()).toList());
    } catch (e) {
      debugPrint('Error guardando settings: $e');
    }
  }

  Future<void> _checkAutoConnect() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastIp = prefs.getString('last_ip');
      final lastPort = prefs.getInt('last_port') ?? kPcDefaultPort;
      if (lastIp != null && lastIp.isNotEmpty) {
        connect(lastIp, port: lastPort);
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
      fetchRecommendations();
    }
  }

  void startDiscovery() {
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
      if (!_foundDevices.any((d) => d.ip == device.ip)) {
        _foundDevices.add(device);
        notifyListeners();
      }
    });

    _discoveryService.startScanning();

    _discoveryTimer?.cancel();
    _discoveryTimer = Timer(const Duration(seconds: 5), () {
      if (_status == ConnectionStatus.searching) {
        _status = ConnectionStatus.disconnected;
        notifyListeners();
      }
    });
  }

  Future<void> connectToDevice(Device device) async {
    await connect(device.ip, port: device.port);
  }

  /// Empareja con el QR de la PC: `playaudio://emparejar?ip=…&puerto=…&codigo=…`.
  /// Devuelve `false` si el texto no es un QR de PlayAudio.
  bool conectarDesdeQr(String texto) {
    final uri = Uri.tryParse(texto.trim());
    if (uri == null || uri.scheme != 'playaudio' || uri.host != 'emparejar') return false;
    final ip = uri.queryParameters['ip'];
    final codigo = uri.queryParameters['codigo'];
    final puerto = int.tryParse(uri.queryParameters['puerto'] ?? '') ?? kPcDefaultPort;
    if (ip == null || ip.isEmpty || codigo == null || codigo.isEmpty) return false;
    _codigoPendiente = codigo;
    connect(ip, port: puerto);
    return true;
  }

  /// Conecta a partir de lo que el usuario escribió: "192.168.1.10" o "192.168.1.10:47778".
  Future<void> connectFromInput(String input) async {
    final texto = input.trim();
    if (texto.isEmpty) return;
    final separador = texto.lastIndexOf(':');
    if (separador > 0) {
      final puerto = int.tryParse(texto.substring(separador + 1));
      if (puerto != null && puerto > 0 && puerto <= 65535) {
        await connect(texto.substring(0, separador), port: puerto);
        return;
      }
    }
    await connect(texto);
  }

  Future<void> connect(String ip, {int port = kPcDefaultPort}) async {
    _ip = ip;
    _port = port;
    _status = ConnectionStatus.connecting;
    notifyListeners();

    try {
      await _socketService.connect(ip, port);
      _status = ConnectionStatus.waitingForApproval;
      notifyListeners();

      // El PAIR_REQUEST ya lo envía onConnectionChange al abrir el socket
      saveSettings(ip, port);

      Future.delayed(const Duration(milliseconds: 500), () {
        if (_status == ConnectionStatus.waitingForApproval ||
            _status == ConnectionStatus.connected) {
          // Usar API centralizada: pedir cola+sugeridas de la PC
          _socketService.getQueueAndSuggestions();
        }
      });
    } catch (e) {
      _status = ConnectionStatus.disconnected;
      notifyListeners();
    }
  }

  // =======================================================
  // PASAR LA MÚSICA ENTRE TELÉFONO Y PC (FEAT-01)
  // =======================================================

  Map<String, dynamic>? _traspasoPendiente;
  Timer? _traspasoTimer;

  Map<String, dynamic> _pistaAJson(TrackInfo t) => {
        'videoId': t.videoId,
        'title': t.title,
        'author': t.author,
        'thumbnailUrl': t.thumbnailUrl,
        'url': t.url,
        'duration': t.duration?.inSeconds,
      };

  /// Pasa la música del teléfono a la última PC usada: cola desde la canción
  /// actual y el segundo en que va. El teléfono sigue sonando hasta que la PC
  /// acepta; si no acepta, todo sigue igual. Devuelve un error o `null`.
  Future<String?> enviarSesionAPc() async {
    final pista = _currentTrack;
    if (!_isLocalMode || pista == null) return 'No hay música sonando en el teléfono';
    final prefs = await SharedPreferences.getInstance();
    final ip = prefs.getString('last_ip');
    final puerto = prefs.getInt('last_port') ?? kPcDefaultPort;
    if (ip == null || ip.isEmpty || ip == 'local') {
      return 'Conecta la PC una vez desde el inicio para poder enviarle la música';
    }
    final desde = (_currentIndex >= 0 && _currentIndex < _queue.length)
        ? _currentIndex
        : _queue.indexWhere((t) => t.videoId == pista.videoId);
    final pistas = desde >= 0 ? _queue.sublist(desde) : [pista];
    _traspasoPendiente = {
      'tracks': pistas.map(_pistaAJson).toList(),
      'position': _currentTime,
    };
    _traspasoTimer?.cancel();
    _traspasoTimer = Timer(const Duration(seconds: 25), _cancelarTraspaso);
    await connect(ip, port: puerto);
    if (_traspasoPendiente != null && _status == ConnectionStatus.disconnected) {
      _cancelarTraspaso();
      return 'No se pudo conectar con la PC ($ip)';
    }
    return null;
  }

  void _completarTraspaso() {
    final traspaso = _traspasoPendiente;
    _traspasoPendiente = null;
    _traspasoTimer?.cancel();
    if (traspaso == null) return;
    _isLocalMode = false;
    _yaEmparejadoEnSesion = true;
    _audioHandler?.stop(); // el teléfono deja de sonar
    _socketService.transferSession(
      List<Map<String, dynamic>>.from(traspaso['tracks'] as List),
      (traspaso['position'] as num).toDouble(),
    );
    notifyListeners();
  }

  /// La PC no aceptó a tiempo: se suelta la conexión y la música sigue en el teléfono.
  void _cancelarTraspaso() {
    if (_traspasoPendiente == null) return;
    _traspasoPendiente = null;
    _traspasoTimer?.cancel();
    if (!_isLocalMode) return;
    _socketService.disconnect();
    _status = ConnectionStatus.connected;
    _ip = 'local';
    notifyListeners();
  }

  /// Trae la música de la PC al teléfono: pausa la PC, pasa a modo local y
  /// sigue en el mismo segundo. Devuelve un error o `null`.
  String? traerSesionDelPc() {
    if (_isLocalMode || !isConnected) return 'No hay conexión con la PC';
    final desde = (_currentIndex >= 0 && _currentIndex < _queue.length) ? _currentIndex : -1;
    final pistas = desde >= 0
        ? _queue.sublist(desde)
        : (_currentTrack != null ? [_currentTrack!] : <TrackInfo>[]);
    if (pistas.isEmpty) return 'La PC no está reproduciendo nada';
    final posicion = _currentTime;
    _socketService.pauseMusic();
    _audioHandler?.salirModoRemoto();
    _isLocalMode = true;
    _ip = 'local';
    _status = ConnectionStatus.connected;
    _socketService.disconnect();
    _queue = List.of(pistas);
    _currentIndex = 0;
    playTrack(pistas.first, inicio: posicion);
    return null;
  }

  /// Refleja en la notificación lo que suena en la PC (modo remoto, FEAT-02).
  void _actualizarNotificacionRemota() {
    final pista = _currentTrack;
    if (_isLocalMode || !isConnected || pista == null) return;
    _audioHandler?.mostrarEstadoPc(
      videoId: pista.videoId,
      titulo: _currentVideoTitle.isNotEmpty ? _currentVideoTitle : pista.title,
      autor: pista.author,
      miniatura: _currentVideoThumbnail.isNotEmpty ? _currentVideoThumbnail : pista.thumbnailUrl,
      tiempo: _currentTime,
      duracion: _totalDuration,
      sonando: _isPlayingMusic,
      appEnPrimerPlano: WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
    );
  }

  void enableLocalMode() {
    _audioHandler?.salirModoRemoto();
    _isLocalMode = true;
    _status = ConnectionStatus.connected;
    _ip = 'local';
    notifyListeners();
    navigatorKey.currentState?.pushReplacement(
      MaterialPageRoute(builder: (_) => const MusicScreen()),
    );
  }

  void disableLocalMode() {
    _isLocalMode = false;
    _status = ConnectionStatus.disconnected;
    _queue.clear();
    _currentIndex = -1;
    _currentTrack = null;
    _isPlayingMusic = false;
    _currentTime = 0;
    _totalDuration = 0;
    _audioHandler?.stop();
    notifyListeners();

    navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
      (Route<dynamic> route) => false,
    );
  }

  void disconnectSilently() {
    _isLocalMode = false;
    _status = ConnectionStatus.disconnected;
    _ip = '';
    _queue.clear();
    _currentIndex = -1;
    _currentTrack = null;
    _isPlayingMusic = false;
    _currentTime = 0;
    _totalDuration = 0;
    _audioHandler?.salirModoRemoto();
    _audioHandler?.stop();
    _socketService.disconnect();
    
    // Solo notifica al arbol de widgets, pero no hace push a home
    // Dejando que el boton "Atrás" de la UI maneje su propia transición
    notifyListeners();
  }

  // =======================================================
  // ESTADO QUE ENVÍA LA PC (modo remoto)
  // =======================================================

  /// Última revisión de STATE_SNAPSHOT aplicada; se reinicia al emparejar.
  int _ultimaRevisionPc = 0;

  /// Si ya se navegó a la pantalla de música en esta sesión (BUG-14).
  bool _yaEmparejadoEnSesion = false;

  List<TrackInfo> _pistasDesdeJson(List<dynamic> items) => items
      .map((item) => TrackInfo(
            videoId: item['videoId'] ?? '',
            title: item['title'] ?? '',
            author: item['author'] ?? '',
            thumbnailUrl: item['thumbnailUrl'] ?? '',
            url: item['url'] ?? '',
            duration: item['duration'] is num
                ? Duration(seconds: (item['duration'] as num).toInt())
                : null,
          ))
      .toList();

  void _aplicarColaPc(dynamic cola, dynamic indice) {
    if (cola is! List) return;
    _queue = _pistasDesdeJson(cola);
    final pcIndex = (indice as num?)?.toInt() ?? -1;
    if (pcIndex >= 0 && pcIndex < _queue.length) {
      _currentIndex = pcIndex;
    } else if (_currentTrack == null && _queue.isNotEmpty) {
      _currentIndex = 0;
    }
  }

  void _aplicarSugeridasPc(dynamic sugeridas) {
    if (sugeridas is! List) return;
    _suggestedTracks = _pistasDesdeJson(sugeridas);
  }

  void _aplicarAjustesPc(dynamic settings, dynamic autoplay) {
    if (settings is Map) {
      if (settings['mixMode'] != null) _mixMode = settings['mixMode'];
      if (settings['skipSilence'] != null) _skipSilence = settings['skipSilence'];
      if (settings['audioQuality'] != null) _audioQuality = settings['audioQuality'];
      if (settings['mixTransitionDuration'] != null) {
        _mixTransitionDuration = settings['mixTransitionDuration'];
      }
      if (settings['equalizerBands'] is List) {
        _equalizerBands = (settings['equalizerBands'] as List)
            .map((e) => (e as num).toDouble())
            .toList();
      }
      final rm = settings['repeatMode'];
      if (rm != null) {
        _repeatMode = switch (rm) {
          'single' => RepeatMode.single,
          'all' || 'list' => RepeatMode.list,
          _ => RepeatMode.off,
        };
      }
    }
    if (autoplay is bool) _autoplaySugeridas = autoplay;
    _guardarSettings();
  }

  void _onDataReceived(dynamic data) {
    if (data['type'] == 'STATE_CHANGED') {
      _volume = (data['volume'] as num).toDouble();
      _isMuted = data['muted'];
      notifyListeners();
    } else if (data['type'] == 'PAIR_ACCEPTED') {
      _status = ConnectionStatus.connected;
      _ultimaRevisionPc = 0;
      _codigoPendiente = null;
      final token = data['token'];
      if (token is String && token.isNotEmpty && token != _tokenPc) {
        _tokenPc = token;
        SharedPreferences.getInstance().then((p) => p.setString('token_pc', token));
      }
      notifyListeners();
      // MEJ-23: avisar si la PC usa un protocolo más viejo
      final versionPc = (data['protocolVersion'] as num?)?.toInt() ?? 1;
      if (versionPc < kProtocolVersion) {
        final ctx = navigatorKey.currentContext;
        if (ctx != null) {
          ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(
            content: Text('La app de la PC es antigua: actualízala para que todo funcione.'),
          ));
        }
      }
      // Traspaso desde el teléfono: ahora que la PC aceptó, se le pasa la música
      if (_traspasoPendiente != null) {
        _completarTraspaso();
        return;
      }
      // Solo la primera vez: en una reconexión el usuario sigue donde estaba (BUG-14)
      if (!_yaEmparejadoEnSesion) {
        _yaEmparejadoEnSesion = true;
        navigatorKey.currentState?.pushReplacement(
          MaterialPageRoute(builder: (_) => const MusicScreen()),
        );
      }
    } else if (data['type'] == 'PAIR_REJECTED') {
      if (_traspasoPendiente != null) {
        _cancelarTraspaso();
        return;
      }
      _codigoPendiente = null;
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

      String pcVideoId = data['videoId'] ?? '';
      if (pcVideoId.isEmpty && pcThumbnail.isNotEmpty) {
        pcVideoId =
            RegExp(r'vi/([^/]+)/').firstMatch(pcThumbnail)?.group(1) ?? '';
      }

      if (_mixMode || _currentTrack == null || _currentTrack!.videoId.isEmpty) {
        if (pcTitle.isNotEmpty) _currentVideoTitle = pcTitle;
        if (pcThumbnail.isNotEmpty) _currentVideoThumbnail = pcThumbnail;
        _currentTrack = TrackInfo(
          videoId: pcVideoId,
          title: _currentVideoTitle,
          author: pcAuthor.isNotEmpty ? pcAuthor : (_currentTrack?.author ?? ''),
          thumbnailUrl: _currentVideoThumbnail,
          url: pcVideoId.isNotEmpty
              ? 'https://www.youtube.com/watch?v=$pcVideoId'
              : '',
        );
      } else {
        final bool esMismoVideo = _currentTrack != null &&
            _currentTrack!.videoId.isNotEmpty &&
            _currentTrack!.videoId == pcVideoId;
        if (esMismoVideo) {
          if (pcTitle.isNotEmpty) _currentVideoTitle = pcTitle;
          if (pcThumbnail.isNotEmpty) _currentVideoThumbnail = pcThumbnail;
          _currentTrack = TrackInfo(
            videoId: pcVideoId,
            title: _currentVideoTitle,
            author:
                pcAuthor.isNotEmpty ? pcAuthor : (_currentTrack?.author ?? ''),
            thumbnailUrl: _currentVideoThumbnail,
            url: pcVideoId.isNotEmpty
                ? 'https://www.youtube.com/watch?v=$pcVideoId'
                : '',
          );
        }
      }

      _currentTime = (data['currentTime'] as num?)?.toDouble() ?? 0;
      _totalDuration = (data['duration'] as num?)?.toDouble() ?? 0;

      if (pcTitle.isNotEmpty) {
        _fetchLyricsIfNeeded(_currentVideoTitle, pcAuthor);
      }
      if (data['isPlaying'] != null) {
        _isPlayingMusic = data['isPlaying'] as bool;
      }
      _actualizarNotificacionRemota();
      notifyListeners();
    } else if (data['type'] == 'STATE_SNAPSHOT') {
      // Estado completo de la PC (MEJ-18). `rev` descarta mensajes atrasados.
      final rev = (data['rev'] as num?)?.toInt() ?? 0;
      if (rev != 0 && rev <= _ultimaRevisionPc) return;
      _ultimaRevisionPc = rev;
      _aplicarColaPc(data['queue'], data['currentIndex']);
      _aplicarSugeridasPc(data['suggestedTracks']);
      _aplicarAjustesPc(data['playbackSettings'], data['autoplaySugeridas']);
      notifyListeners();
    } else if (data['type'] == 'SYNC_ALL_SETTINGS') {
      // Compatibilidad con PC sin actualizar
      _aplicarAjustesPc(data['playbackSettings'], data['autoplaySugeridas']);
      notifyListeners();
    } else if (data['type'] == 'MUSIC_ENDED') {
      // En modo remoto la PC avanza en la cola automaticamente
      // Solo actualizamos UI si no estamos conectados
      if (!isConnected) {
        _onTrackEnded();
      }
    } else if (data['type'] == 'MUSIC_ERROR') {
      final errorVideoId = data['videoId'] as String?;
      if (errorVideoId != null && errorVideoId.isNotEmpty) {
        _queue.removeWhere((t) => t.url.contains(errorVideoId));
        if (_currentIndex >= _queue.length) {
          _currentIndex = _queue.isEmpty ? -1 : _queue.length - 1;
        }
        if (!isConnected) _syncQueue();
      }
      notifyListeners();
    } else if (data['type'] == 'RESTORE_QUEUE' ||
        data['type'] == 'SYNC_QUEUE_FROM_PC' ||
        data['type'] == 'QUEUE_AND_SUGGESTIONS_UPDATE' ||
        data['type'] == 'SUGGESTIONS_UPDATE') {
      // Compatibilidad con PC sin actualizar
      if (data['queue'] != null) _aplicarColaPc(data['queue'], data['currentIndex']);
      _aplicarSugeridasPc(data['suggestedTracks']);
      if (data['autoplaySugeridas'] != null) {
        _autoplaySugeridas = data['autoplaySugeridas'] as bool;
      }
      notifyListeners();
    } else if (data['type'] == 'FORCE_DISCONNECT') {
      _audioHandler?.salirModoRemoto();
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

  void solicitarEstadoActual() {
  if (isConnected) {
    _socketService.requestCurrentState();
    // Usar API centralizada
    _socketService.getQueueAndSuggestions();
  }
}

// Solicitar cola y sugeridas a la PC (para abrir el sheet)
void solicitarColaYSugeridas() {
  if (isConnected) {
    _socketService.getQueueAndSuggestions();
  }
}

  void _executeWhenConnected(void Function() action) async {
    if (isConnected) {
      action();
      return;
    }
    // Socket abierto pero la PC aún no aprobó el emparejamiento: reconectar aquí
    // cerraría la solicitud pendiente y entraría en bucle. La PC ignora los
    // comandos sin emparejar y envía su estado al aceptar.
    if (_socketService.isConnected) return;
    // Tras una caída, SocketService ya reintenta solo; no reiniciarlo.
    if (_socketService.isReconnecting) return;
    if (_ip.isNotEmpty && _ip != 'local') {
      try {
        // Usar el mismo puerto de la última conexión: si no, SocketService
        // reintentaría contra un puerto donde la PC no escucha.
        await connect(_ip, port: _port);
        await Future.delayed(const Duration(milliseconds: 800));
        if (isConnected) action();
      } catch (e) {
        debugPrint('Fallo al auto-reconectar: $e');
      }
    }
  }

  void setVolume(double value) {
    _volume = value;
    notifyListeners();
    if (_isLocalMode) {
      _audioHandler?.volumen(value.toInt());
      return;
    }
    _executeWhenConnected(() => _socketService.setVolume(value.toInt()));
  }

  void toggleMute() {
    _isMuted = !_isMuted;
    notifyListeners();
    _executeWhenConnected(() => _socketService.toggleMute());
  }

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

  final YoutubeExplode _yt = YoutubeExplode();
  bool _isPlayingMusic = false;
  double _musicVolume = 50;

  bool get isPlayingMusic => _isPlayingMusic;
  double get musicVolume => _musicVolume;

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

  Future<List<Video>> searchVideos(String query) async {
    try {
      final searchList = await _yt.search.search(query);
      final results = <Video>[];
      for (final item in searchList.take(30)) {
        if (item is Video) results.add(item);
      }
      final musicaKeywords = [
        'music', 'song', 'official', 'audio', 'lyrics', 'live',
        'concert', 'playlist', 'álbum', 'album'
      ];
      final filtered = results.where((v) {
        final titleLower = v.title.toLowerCase();
        final tieneKeywordMusica =
            musicaKeywords.any((k) => titleLower.contains(k));
        final duracionMinutos = v.duration?.inMinutes ?? 0;
        return tieneKeywordMusica || duracionMinutos < 20;
      }).take(15).toList();
      return filtered;
    } catch (e) {
      debugPrint('Error buscando videos: $e');
      return [];
    }
  }

  Future<List<Playlist>> searchPlaylists(String query) async {
    try {
      final searchList =
          await _yt.search.searchContent(query, filter: TypeFilters.playlist);
      final results = <Playlist>[];
      for (final item in searchList) {
        if (item is SearchPlaylist) {
          results.add(Playlist(
            item.id.value,
            item.title,
            '${item.videoCount} videos',
            item.thumbnails.isNotEmpty
                ? item.thumbnails.last.url.toString()
                : '',
          ));
        }
      }
      return results.take(15).toList();
    } catch (e) {
      debugPrint('Error buscando playlists: $e');
      return [];
    }
  }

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
      debugPrint('Error cargando playlist: $e');
      return [];
    }
  }

  void addPlaylistToQueue(List<TrackInfo> tracks) {
    if (tracks.isEmpty) return;
    if (!_isLocalMode && isConnected) {
      for (final t in tracks) {
        addToQueue(t);
      }
      return;
    }
    for (final t in tracks) {
      _queue.add(TrackInfo(
          videoId: t.videoId,
          title: t.title,
          author: t.author,
          thumbnailUrl: t.thumbnailUrl,
          url: t.url,
          duration: t.duration));
    }
    _syncQueue();
    notifyListeners();
  }

  void playPlaylist(List<TrackInfo> tracks) {
  if (tracks.isEmpty) return;

  if (!_isLocalMode && isConnected) {
    // Modo remoto: enviar playlist completa a la PC
    final trackList = tracks.map((t) => {
      'videoId': t.videoId,
      'title': t.title,
      'author': t.author,
      'thumbnailUrl': t.thumbnailUrl,
      'url': t.url,
    }).toList();
    _socketService.playPlaylistFromRemote(trackList);
    return;
  }

  _queue.clear();
  _currentIndex = -1;
  _currentTrack = null;
  addPlaylistToQueue(tracks);
  if (_queue.isNotEmpty) playTrack(_queue.first);
  _syncQueue();
}

  void playTrack(TrackInfo track, {bool addToQueueIfPlaying = false, double inicio = 0}) {
  // Modo remoto: delegar todo a la PC
  if (!_isLocalMode && isConnected) {
    final trackMap = {
      'videoId': track.videoId,
      'title': track.title,
      'author': track.author,
      'thumbnailUrl': track.thumbnailUrl,
      'url': track.url,
    };
    if (addToQueueIfPlaying && _isPlayingMusic) {
      _socketService.addToQueueRemote(trackMap);
    } else {
      _socketService.playTrackFromRemote(trackMap);
    }
    // Actualizar UI inmediatamente para buena UX
    _currentTrack = track;
    _currentVideoTitle = track.title;
    _currentVideoThumbnail = track.thumbnailUrl;
    _isPlayingMusic = true;
    _agregarAlHistorial(track);
    _fetchLyricsIfNeeded(track.title, track.author);
    notifyListeners();
    return;
  }

  if (addToQueueIfPlaying && _isPlayingMusic) {
    _queue.add(track);
    _syncQueue();
    notifyListeners();
    return;
  }

  _currentTrack = track;
  _lastTrack = track;
    
    // Guardar _lastTrack en persistencia
    try {
      SharedPreferences.getInstance().then((prefs) {
        final trackMap = {
          'videoId': track.videoId,
          'title': track.title,
          'author': track.author,
          'thumbnailUrl': track.thumbnailUrl,
          'url': track.url,
        };
        prefs.setString('lastTrackInfo', jsonEncode(trackMap));
      });
    } catch (e) {
      debugPrint('Error guardando lastTrack: $e');
    }

    _currentVideoTitle = track.title;
    _currentVideoThumbnail = track.thumbnailUrl;
    _currentTime = inicio;
    _totalDuration = 0;

    final idx = _queue.indexWhere((t) => t.videoId == track.videoId);
    if (idx == -1) {
      _queue.add(track);
      _currentIndex = _queue.length - 1;
    } else {
      _currentIndex = idx;
    }
    _isPlayingMusic = true;
    _agregarAlHistorial(track);

    if (_isLocalMode) {
      _audioHandler?.reproducir(track, inicio: inicio);
    }

    _syncQueue();
    notifyListeners();

    // _executeWhenConnected(() => _socketService.playMusic(track.url)); // Removed as handled by remote block
    _fetchLyricsIfNeeded(track.title, track.author);
    // Sugeridas solo en modo local
    if (_isLocalMode) {
      _buscarSugeridas(track);
    }
    _consultarValoracion(track.videoId);
    _ensureQueueBuffer();
}

  Future<void> _fetchLyricsIfNeeded(String title, String author) async {
    final key = '$title-$author';
    if (_lastLyricsKey == key) return;
    _lastLyricsKey = key;

    _isLoadingLyrics = true;
    _currentLyrics = null;
    notifyListeners();

    final durationToUse = _totalDuration > 0
        ? _totalDuration.toInt()
        : (_currentTrack?.duration?.inSeconds ?? 0);
    _currentLyrics = await LyricsService.fetchLyrics(title, author,
        durationSecs: durationToUse);
    _isLoadingLyrics = false;
    notifyListeners();
  }

  void playMusic(String videoUrl) {
    _isPlayingMusic = true;
    _currentTime = 0;
    _totalDuration = 0;
    notifyListeners();
    if (_isLocalMode && _currentTrack != null) {
      _audioHandler?.play();
    } else {
      _executeWhenConnected(() => _socketService.playMusic(videoUrl));
    }
  }

  void pauseMusic() {
    _isPlayingMusic = false;
    notifyListeners();
    if (_isLocalMode) {
      _audioHandler?.pause();
    } else {
      _executeWhenConnected(() => _socketService.pauseMusic());
    }
  }

  void togglePlayPause() {
    if (_isPlayingMusic) {
      pauseMusic();
    } else {
      if (_currentTrack != null && _currentTrack!.url.isNotEmpty) {
        _isPlayingMusic = true;
        notifyListeners();
        if (_isLocalMode) {
          _audioHandler?.play();
        } else {
          // Reanudar sin recargar el video (antes MUSIC_PLAY con #t=, BUG-08)
          _socketService.resumeRemote();
        }
      } else if (isConnected && !_isLocalMode) {
        _socketService.requestCurrentState();
      }
    }
  }

  void nextTrack() {
    // En remoto la PC decide cuál es la siguiente (cola, repetición, sugeridas)
    if (!_isLocalMode && isConnected) {
      _socketService.nextRemote();
      return;
    }
    if (_queue.isEmpty && _suggestedTracks.isEmpty) return;
    if (_repeatMode == RepeatMode.single) {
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
      final sugerida = _suggestedTracks.removeAt(0);
      _queue.add(sugerida);
      _currentIndex = _queue.length - 1;
      _syncQueue();
      playTrack(sugerida);
    }
    _ensureQueueBuffer();
  }

  void previousTrack() {
    if (!_isLocalMode && isConnected) {
      _socketService.previousRemote();
      return;
    }
    if (_queue.isEmpty) return;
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

  void seekTo(double seconds) {
    _currentTime = seconds;
    notifyListeners();
    if (_isLocalMode) {
      _audioHandler?.seek(Duration(milliseconds: (seconds * 1000).round()));
    } else {
      _executeWhenConnected(() => _socketService.seekTo(seconds));
    }
  }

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

  void addToQueue(TrackInfo track) {
  // Modo remoto: agregar a la cola de la PC
  if (!_isLocalMode && isConnected) {
    _socketService.addToQueueRemote({
      'videoId': track.videoId,
      'title': track.title,
      'author': track.author,
      'thumbnailUrl': track.thumbnailUrl,
      'url': track.url,
    });
    return;
  }

  final nuevaInstancia = TrackInfo(
    videoId: track.videoId,
    title: track.title,
    author: track.author,
    thumbnailUrl: track.thumbnailUrl,
    url: track.url,
    duration: track.duration,
  );
  _queue.add(nuevaInstancia);
  _syncQueue();
  notifyListeners();
}

  void removeFromQueue(int index) {
  // Modo remoto: eliminar de la cola de la PC
  if (!_isLocalMode && isConnected) {
    _socketService.removeFromQueueRemote(index);
    return;
  }

  if (index < 0 || index >= _queue.length) return;
  _queue.removeAt(index);

  if (index == _currentIndex) {
    if (_isPlayingMusic && _queue.isNotEmpty) {
      if (index < _queue.length) {
        playTrack(_queue[index]);
      } else {
        _socketService.pauseMusic();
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
  _syncQueue();
  notifyListeners();
  _ensureQueueBuffer();
}

void clearQueue() {
  if (!_isLocalMode && isConnected) {
    _socketService.clearQueueRemote();
    return;
  }

  _queue.clear();
  _currentIndex = -1;
  _currentTrack = null;
  _isPlayingMusic = false;
  if (_isLocalMode) {
    _audioHandler?.pause();
    _syncQueue();
  }
  notifyListeners();
}

  void reorderQueue(int oldIndex, int newIndex) {
  // Modo remoto: reordenar en la PC
  if (!_isLocalMode && isConnected) {
    final destino = oldIndex < newIndex ? newIndex - 1 : newIndex;
    _socketService.reorderQueueRemote(oldIndex, destino);
    return;
  }

  if (oldIndex < newIndex) newIndex -= 1;
  final TrackInfo item = _queue.removeAt(oldIndex);
  _queue.insert(newIndex, item);

  if (_currentIndex == oldIndex) {
    _currentIndex = newIndex;
  } else if (oldIndex < _currentIndex && newIndex >= _currentIndex) {
    _currentIndex--;
  } else if (oldIndex > _currentIndex && newIndex <= _currentIndex) {
    _currentIndex++;
  }
  _syncQueue();
  notifyListeners();
}

  Future<void> recargarSugeridas() async {
  // Modo remoto: pedir a la PC que recargue
  if (!_isLocalMode && isConnected) {
    _socketService.reloadSuggestionsRemote();
    return;
  }
  if (_currentTrack != null) {
    await _buscarSugeridas(_currentTrack!, forceRefresh: true);
  } else if (_queue.isNotEmpty) {
    await _buscarSugeridas(_queue.last, forceRefresh: true);
  }
}

  /// Fin de la canción en modo local (lo avisa el motor). El modo mezcla no
  /// aplica aquí: el crossfade solo existe en la PC (BUG-17).
  void _onTrackEnded() {
    if (!_isLocalMode) return;
    if (_repeatMode == RepeatMode.single && _currentTrack != null) {
      playTrack(_currentTrack!);
      return;
    }
    _avanzarOPausar();
  }

  void setMusicVolume(double value) {
    if (!isConnected) return;
    _musicVolume = value;
    notifyListeners();
    _socketService.setMusicVolume(value);
  }

  void toggleAutoplaySugeridas() {
  // Modo remoto: notificar a la PC
  if (!_isLocalMode && isConnected) {
    _socketService.toggleAutoplaySugeridasRemote();
    // Actualizar UI optimistamente (la PC confirmara via QUEUE_AND_SUGGESTIONS_UPDATE)
    _autoplaySugeridas = !_autoplaySugeridas;
    notifyListeners();
    return;
  }
  _autoplaySugeridas = !_autoplaySugeridas;
  notifyListeners();
  _syncSettings();
}

  List<TrackInfo> _getMasEscuchadas() {
    final sorted = _historialReproducciones.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.take(10).map((e) {
      final enRecientes =
          _recientes.where((t) => t.videoId == e.key).firstOrNull;
      final enCola = _queue.where((t) => t.videoId == e.key).firstOrNull;
      final track = enRecientes ?? enCola;
      if (track != null) return track;
      return TrackInfo(
        videoId: e.key,
        title: 'Unknown',
        author: 'Unknown',
        thumbnailUrl: '',
        url: '',
      );
    }).where((t) => t.title != 'Unknown').toList();
  }

  void _agregarAlHistorial(TrackInfo track) {
    _recientes.removeWhere((t) => t.videoId == track.videoId);
    _recientes.insert(0, track);
    if (_recientes.length > 20) _recientes.removeLast();
    _historialReproducciones[track.videoId] =
        (_historialReproducciones[track.videoId] ?? 0) + 1;
    _guardarHistorial();
    notifyListeners();
  }

  Future<void> _guardarHistorial() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final recientesIds = _recientes
          .map((t) => '${t.videoId}|${t.title}|${t.author}|${t.thumbnailUrl}')
          .toList();
      await prefs.setStringList('historial_recientes', recientesIds);
      final entradas = _historialReproducciones.entries
          .map((e) => '${e.key}:${e.value}')
          .toList();
      await prefs.setStringList('historial_conteo', entradas);
    } catch (e) {
      debugPrint('Error guardando historial: $e');
    }
  }

  Future<void> _cargarHistorial() async {
    try {
      final prefs = await SharedPreferences.getInstance();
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

  Future<void> _cargarLikedVideos() async {
    if (!_isLoggedIn) return;
    try {
      _likedVideos = await _youtubeService.getLikedVideos();
      notifyListeners();
    } catch (e) {
      debugPrint('Error cargando videos gustados: $e');
    }
  }

  Future<void> _consultarValoracion(String videoId) async {
    if (!_isLoggedIn) {
      _valoracionActual = 'none';
      notifyListeners();
      return;
    }
    _valoracionActual = await _youtubeService.obtenerValoracion(videoId);
    notifyListeners();
  }

  Future<bool> darLikeActual() async {
    if (_currentTrack == null || !_isLoggedIn) return false;
    final videoId = _currentTrack!.videoId;
    if (_valoracionActual == 'like') {
      final ok = await _youtubeService.quitarValoracion(videoId);
      if (ok) { _valoracionActual = 'none'; notifyListeners(); }
      return ok;
    } else {
      final ok = await _youtubeService.darLike(videoId);
      if (ok) { _valoracionActual = 'like'; notifyListeners(); }
      return ok;
    }
  }

  Future<bool> darDislikeActual() async {
    if (_currentTrack == null || !_isLoggedIn) return false;
    final videoId = _currentTrack!.videoId;
    if (_valoracionActual == 'dislike') {
      final ok = await _youtubeService.quitarValoracion(videoId);
      if (ok) { _valoracionActual = 'none'; notifyListeners(); }
      return ok;
    } else {
      final ok = await _youtubeService.darDislike(videoId);
      if (ok) { _valoracionActual = 'dislike'; notifyListeners(); }
      return ok;
    }
  }

  Future<void> _buscarSugeridas(TrackInfo track,
      {bool forceRefresh = false}) async {
    _fetchingSugeridas = true;
    notifyListeners();
    try {
      final nuevasSugeridas = <TrackInfo>[];

      bool esMusica(String titulo) {
        final musicaKeywords = [
          'music', 'song', 'official', 'audio', 'lyrics', 'live',
          'concert', 'álbum', 'album', 'remix', 'cover'
        ];
        return musicaKeywords.any((k) => titulo.toLowerCase().contains(k));
      }

      try {
        final video = await _yt.videos.get(VideoId(track.videoId));
        final relatedVideos = await _yt.videos.getRelatedVideos(video);
        var lista = relatedVideos?.toList() ?? [];
        if (forceRefresh) lista.shuffle();
        for (final v in lista.take(15)) {
          if (!_esDuplicado(v.id.value) && esMusica(v.title)) {
            nuevasSugeridas.add(TrackInfo.desdeVideo(
              videoId: v.id.value,
              title: v.title,
              author: v.author,
              thumbnailUrl: v.thumbnails.mediumResUrl,
            ));
          }
        }
      } catch (e) {}

      if (nuevasSugeridas.length < 5 && _queue.length > 1) {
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
          } catch (e) {}
        }
      }

      if (nuevasSugeridas.length < 5) {
        final tituloLimpio =
            track.title.replaceAll(RegExp(r'[^\w\s]'), '').trim();
        String query = forceRefresh
            ? 'Mix ${track.author}'
            : '$tituloLimpio ${track.author} music';
        if (nuevasSugeridas.isEmpty && forceRefresh) {
          query = 'Songs similar to ${track.author} music';
        }
        final searchList = await _yt.search.search(query);
        for (final video in searchList.take(15)) {
          if (video is Video &&
              !_esDuplicado(video.id.value) &&
              esMusica(video.title)) {
            nuevasSugeridas.add(TrackInfo.desdeVideo(
              videoId: video.id.value,
              title: video.title,
              author: video.author,
              thumbnailUrl: video.thumbnails.mediumResUrl,
            ));
          }
        }
      }

      if (forceRefresh) nuevasSugeridas.shuffle();
      _suggestedTracks = nuevasSugeridas.take(15).toList();
    } catch (e) {}
    _fetchingSugeridas = false;
    _syncSuggestions();
    notifyListeners();
  }

  bool _esDuplicado(String videoId) {
    return _queue.any((t) => t.videoId == videoId) ||
        _suggestedTracks.any((t) => t.videoId == videoId) ||
        _currentTrack?.videoId == videoId;
  }

  /// Nombre del modo de repetición que entiende la PC (BUG-11).
  String _repeatModeParaPc() => switch (_repeatMode) {
        RepeatMode.off => 'none',
        RepeatMode.list => 'all',
        RepeatMode.single => 'single',
      };

  void _syncSettings() {
    _executeWhenConnected(() {
      _socketService.syncSettings(
          _repeatModeParaPc(), _autoplaySugeridas);
    });
  }

  void _syncSuggestions() {
    _executeWhenConnected(() {
      final List<Map<String, dynamic>> suggestionsData =
          _suggestedTracks.map((t) => {
                'videoId': t.videoId,
                'title': t.title,
                'author': t.author,
                'thumbnailUrl': t.thumbnailUrl,
                'duration': t.duration?.inSeconds,
                'url': t.url,
              }).toList();
      _socketService.syncSuggestions(suggestionsData);
    });
  }

  Future<void> _ensureQueueBuffer() async {
    if (!_autoplaySugeridas || _fetchingSugeridas) return;
    if (_suggestedTracks.length < 5) {
      final seed = _queue.isNotEmpty ? _queue.last : _currentTrack;
      if (seed != null) await _buscarSugeridas(seed);
    }
  }

  void _syncQueue() {
    _executeWhenConnected(() {
      final queueData = _queue
          .map((t) => {
                'videoId': t.videoId,
                'title': t.title,
                'author': t.author,
                'thumbnailUrl': t.thumbnailUrl,
                'url': t.url,
                'duration': t.duration?.inSeconds,
              })
          .toList();
      _socketService.syncQueue(queueData);
    });
  }

  Future<void> saveSettings(String ip, [int port = kPcDefaultPort]) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('last_ip', ip);
    await prefs.setInt('last_port', port);
  }
}