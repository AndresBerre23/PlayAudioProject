import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/youtube/v3.dart';
import 'package:flutter/foundation.dart';

class YouTubeService {
  // Scopes: lectura + escritura para likes
  static final _googleSignIn = GoogleSignIn(
    scopes: [
      YouTubeApi.youtubeScope,
    ],
  );

  YouTubeApi? _youtubeApi;
  GoogleSignInAccount? _currentUser;
  // Bandera para evitar llamadas cuando la cuota esta excedida
  DateTime? _quotaExcedidaHasta;

  GoogleSignInAccount? get currentUser => _currentUser;

  // Iniciar Sesion con Google
  Future<GoogleSignInAccount?> signIn() async {
    try {
      final account = await _googleSignIn.signIn();
      if (account != null) {
        _currentUser = account;
        // Obtener cliente HTTP autenticado
        final httpClient = await _googleSignIn.authenticatedClient();
        if (httpClient != null) {
          _youtubeApi = YouTubeApi(httpClient);
          debugPrint('YouTube API inicializada correctamente');
        }
      }
      return account;
    } catch (error) {
      debugPrint('Error en Google Sign-In: $error');
      return null;
    }
  }

  // Restaurar sesion silenciosamente
  Future<GoogleSignInAccount?> signInSilently() async {
    try {
      final account = await _googleSignIn.signInSilently();
      if (account != null) {
        _currentUser = account;
        final httpClient = await _googleSignIn.authenticatedClient();
        if (httpClient != null) {
          _youtubeApi = YouTubeApi(httpClient);
          debugPrint('Sesión restaurada y YouTube API inicializada');
        }
      }
      return account;
    } catch (error) {
      debugPrint('Error restaurando sesión: $error');
      return null;
    }
  }

  // Cerrar Sesion
  Future<void> signOut() async {
    await _googleSignIn.disconnect();
    _currentUser = null;
    _youtubeApi = null;
  }

  // Obtener videos recomendados
  Future<List<Map<String, String>>> getRecommendedVideos() async {
    if (_youtubeApi == null) return [];

    try {
      List<Map<String, String>> videos = [];
      Set<String> idsAgregados = {};

      // 1. Obtener videos gustados del usuario (playlist "LL")
      try {
        final likedResponse = await _youtubeApi!.playlistItems.list(
          ['snippet'],
          playlistId: 'LL',
          maxResults: 10,
        );

        if (likedResponse.items != null && likedResponse.items!.isNotEmpty) {
          // Recopilar hasta 3 artistas/canales distintos
          Set<String> artistas = {};
          for (var item in likedResponse.items!) {
            final canal = item.snippet?.videoOwnerChannelTitle ?? '';
            if (canal.isNotEmpty && artistas.length < 3) {
              artistas.add(canal);
            }
          }

          // Buscar musica similar de cada artista
          for (var artista in artistas) {
            final searchResponse = await _youtubeApi!.search.list(
              ['snippet'],
              q: '$artista music',
              type: ['video'],
              videoCategoryId: '10',
              maxResults: 5,
            );
            if (searchResponse.items != null) {
              for (var item in searchResponse.items!) {
                final videoId = item.id?.videoId;
                if (videoId != null && !idsAgregados.contains(videoId)) {
                  idsAgregados.add(videoId);
                  videos.add({
                    'id': videoId,
                    'title': item.snippet?.title ?? '',
                    'thumbnail': item.snippet?.thumbnails?.high?.url ?? '',
                    'channel': item.snippet?.channelTitle ?? '',
                  });
                }
              }
            }
          }
        }
      } catch (e) {
        debugPrint('Error con videos gustados: $e');
      }

      // 2. Complementar con musica popular si hay pocos resultados
      if (videos.length < 5) {
        try {
          final popularResponse = await _youtubeApi!.videos.list(
            ['snippet'],
            chart: 'mostPopular',
            videoCategoryId: '10',
            maxResults: 15,
          );
          if (popularResponse.items != null) {
            for (var item in popularResponse.items!) {
              final id = item.id ?? '';
              if (id.isNotEmpty && !idsAgregados.contains(id)) {
                idsAgregados.add(id);
                videos.add({
                  'id': id,
                  'title': item.snippet?.title ?? '',
                  'thumbnail': item.snippet?.thumbnails?.high?.url ?? '',
                  'channel': item.snippet?.channelTitle ?? '',
                });
              }
            }
          }
        } catch (e) {
          debugPrint('Error con musica popular: $e');
        }
      }

      return videos;

    } catch (e) {
      debugPrint('Error obteniendo recomendaciones: $e');
      return [];
    }
  }

  // Dar like a un video
  Future<bool> darLike(String videoId) async {
    if (_youtubeApi == null || _quotaExcedida) return false;
    try {
      await _youtubeApi!.videos.rate(videoId, 'like');
      return true;
    } catch (e) {
      _manejarErrorQuota(e);
      debugPrint('Error dando like: $e');
      return false;
    }
  }

  // Dar dislike a un video
  Future<bool> darDislike(String videoId) async {
    if (_youtubeApi == null || _quotaExcedida) return false;
    try {
      await _youtubeApi!.videos.rate(videoId, 'dislike');
      return true;
    } catch (e) {
      _manejarErrorQuota(e);
      debugPrint('Error dando dislike: $e');
      return false;
    }
  }

  // Quitar valoracion de un video
  Future<bool> quitarValoracion(String videoId) async {
    if (_youtubeApi == null || _quotaExcedida) return false;
    try {
      await _youtubeApi!.videos.rate(videoId, 'none');
      return true;
    } catch (e) {
      _manejarErrorQuota(e);
      debugPrint('Error quitando valoracion: $e');
      return false;
    }
  }

  // Verificar si la cuota esta excedida
  bool get _quotaExcedida {
    if (_quotaExcedidaHasta == null) return false;
    if (DateTime.now().isAfter(_quotaExcedidaHasta!)) {
      _quotaExcedidaHasta = null;
      return false;
    }
    return true;
  }

  // Manejar error de cuota (bloquea por 1 hora)
  void _manejarErrorQuota(dynamic e) {
    if (e.toString().contains('403') || e.toString().contains('quota')) {
      _quotaExcedidaHasta = DateTime.now().add(const Duration(hours: 1));
      debugPrint('Cuota de YouTube API excedida, pausando llamadas por 1 hora');
    }
  }

  // Obtener valoracion actual del usuario para un video
  Future<String> obtenerValoracion(String videoId) async {
    if (_youtubeApi == null || _quotaExcedida) return 'none';
    try {
      final response = await _youtubeApi!.videos.getRating([videoId]);
      if (response.items != null && response.items!.isNotEmpty) {
        return response.items!.first.rating ?? 'none';
      }
      return 'none';
    } catch (e) {
      _manejarErrorQuota(e);
      debugPrint('Error obteniendo valoracion: $e');
      return 'none';
    }
  }

  // Obtener solo videos gustados
  Future<List<Map<String, String>>> getLikedVideos() async {
    if (_youtubeApi == null) return [];

    try {
      final likedResponse = await _youtubeApi!.playlistItems.list(
        ['snippet'],
        playlistId: 'LL', // Playlist de "Me gusta"
        maxResults: 20,
      );

      if (likedResponse.items == null || likedResponse.items!.isEmpty) {
        return [];
      }

      return likedResponse.items!.map((item) {
        final snippet = item.snippet!;
        final resourceId = snippet.resourceId;
        return {
          'id': resourceId?.videoId ?? '',
          'title': snippet.title ?? '',
          'thumbnail': snippet.thumbnails?.high?.url ?? '',
          'channel': snippet.videoOwnerChannelTitle ?? snippet.channelTitle ?? '',
        };
      }).where((v) => v['id']!.isNotEmpty).toList();

    } catch (e) {
      debugPrint('Error obteniendo videos gustados: $e');
      return [];
    }
  }
}
