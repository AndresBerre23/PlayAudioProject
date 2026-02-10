// Modelo de informacion de una cancion/track
class TrackInfo {
  final String videoId;
  final String title;
  final String author;
  final String thumbnailUrl;
  final String url;
  final Duration? duration;

  TrackInfo({
    required this.videoId,
    required this.title,
    required this.author,
    required this.thumbnailUrl,
    required this.url,
    this.duration,
  });

  // Crear desde resultado de busqueda (youtube_explode)
  factory TrackInfo.desdeVideo({
    required String videoId,
    required String title,
    required String author,
    required String thumbnailUrl,
  }) {
    return TrackInfo(
      videoId: videoId,
      title: title,
      author: author,
      thumbnailUrl: thumbnailUrl,
      url: 'https://www.youtube.com/watch?v=$videoId',
    );
  }

  // Crear desde mapa de recomendacion
  factory TrackInfo.desdeRecomendacion(Map<String, String> map) {
    final id = map['id'] ?? '';
    return TrackInfo(
      videoId: id,
      title: map['title'] ?? '',
      author: map['channel'] ?? '',
      thumbnailUrl: map['thumbnail'] ?? '',
      url: 'https://www.youtube.com/watch?v=$id',
    );
  }
}
