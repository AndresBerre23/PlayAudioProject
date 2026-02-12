import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import '../models/track_info.dart';
import '../services/discovery_service.dart';
import '../services/socket_service.dart';
import '../services/youtube_service.dart';

// Modelo simple para Playlists en UI
class Playlist {
  final String id;
  final String title;
  final String author;
  final String thumbnailUrl;

  Playlist(this.id, this.title, this.author, this.thumbnailUrl);
}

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
    // Iniciar ambas tareas en paralelo (no awaitamos tryRestoreSession para no bloquear checkAutoConnect)
    tryRestoreSession();
    _checkAutoConnect();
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
      String deviceName = 'Móvil Flutter';
      try {
        deviceName = Platform.localHostname;
      } catch (e) {
        // Fallback si falla obtener hostname
      }
      
      _socketService.requestPairing(deviceName);
      saveSettings(ip); // Guardar IP para futuro uso rápido
      
      // Pedir cola actual al PC por si ya hay una sesión activa
      Future.delayed(const Duration(milliseconds: 500), () {
        if (_status == ConnectionStatus.waitingForApproval || _status == ConnectionStatus.connected) {
           _socketService.getQueue();
           _syncSettings(); // Enviar configuracion actual
           _syncSuggestions(); // Enviar sugerencias actuales
        }
      });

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
        
        // Intentar restaurar indice actual si es posible, o resetear
        if (_currentIndex >= _queue.length) {
          _currentIndex = _queue.isEmpty ? -1 : 0;
        }
        notifyListeners();
      }
    } else if (data['type'] == 'FORCE_DISCONNECT') {
      // El PC nos desconectó
      _socketService.disconnect();
      _status = ConnectionStatus.disconnected;
      _queue.clear();
      _currentIndex = -1;
      _currentTrack = null;
      _isPlayingMusic = false;
      notifyListeners();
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
      return searchList.take(15).toList();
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
    if (!isConnected) return;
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
    _syncQueue(); // Sincronizar cambios en cola (si se agregó)
    notifyListeners();
    _socketService.playMusic(track.url);
    // Buscar sugeridas basadas en el track actual
    _buscarSugeridas(track);
    // Consultar valoracion del video
    _consultarValoracion(track.videoId);
    // Asegurar buffer para modo autonomo PC
    _ensureQueueBuffer();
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
      
      // Estrategia 1: Videos Relacionados
      try {
           // Necesitamos un objeto Video, intentamos obtenerlo primero
           var video = await _yt.videos.get(VideoId(track.videoId));
           final relatedVideos = await _yt.videos.getRelatedVideos(video);
           
           var listaRelacionados = relatedVideos?.toList() ?? [];
           if (forceRefresh) listaRelacionados.shuffle();

           for (final v in listaRelacionados.take(10)) {
              if (!_esDuplicado(v.id.value)) {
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

      // Estrategia 2: Si no hay suficientes relacionados, buscar "Mix" o "Radio"
      if (nuevasSugeridas.length < 5) {
         final tituloLimpio = track.title.replaceAll(RegExp(r'[^\w\s]'), '').trim();
         String query = forceRefresh 
            ? 'Mix ${track.author}' 
            : '${tituloLimpio} ${track.author}';
         
         if (nuevasSugeridas.isEmpty && forceRefresh) {
             query = 'Songs similar to ${track.author}';
         }

         final searchList = await _yt.search.search(query);
         for (final video in searchList.take(10)) {
            if (!_esDuplicado(video.id.value)) {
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
    super.dispose();
  }

  // Sincronizar ajustes con PC
  void _syncSettings() {
    if (!isConnected) return;
    _socketService.syncSettings(
      _repeatMode.toString().split('.').last, // 'off', 'list', 'single'
      _autoplaySugeridas
    );
  }

  // Sincronizar lista de sugerencias con PC
  void _syncSuggestions() {
    if (!isConnected) return;
    final List<Map<String, dynamic>> suggestionsData = _suggestedTracks.map((t) => {
      'videoId': t.videoId,
      'title': t.title,
      'author': t.author,
      'thumbnailUrl': t.thumbnailUrl,
      'duration': t.duration,
      'url': t.url
    }).toList();
    
    _socketService.syncSuggestions(suggestionsData);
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
    if (!isConnected) return;
    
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
  }

  // Guardar IP en preferencias
  Future<void> saveSettings(String ip) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('last_ip', ip);
  }
}
