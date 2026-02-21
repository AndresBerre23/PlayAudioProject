import 'dart:convert';
import 'package:http/http.dart' as http;

// Clase para representar una linea de letra sincronizada
class LrcLine {
  final Duration time;
  final String text;

  LrcLine({required this.time, required this.text});
}

class LyricsService {
  static const String _baseUrl = 'https://lrclib.net/api';

  // Buscar letra sincronizada con estrategia de reintentos
  static Future<List<LrcLine>?> fetchLyrics(String title, String artist, {int durationSecs = 0}) async {
    try {
      final cleanTitle = _cleanTitle(title);
      final cleanArtist = _cleanArtist(artist);
      
      // Intento 1: Titulo limpio y Artista limpio
      var result = await _searchApi(trackName: cleanTitle, artistName: cleanArtist, targetSeconds: durationSecs);
      if (result != null) return result;

      // Intento 2: Solo el Titulo limpio (Si YouTube junto "Artista - Titulo")
      result = await _searchApi(trackName: cleanTitle, artistName: '', targetSeconds: durationSecs);
      if (result != null) return result;

      // Intento 3: Dividir titulo crudo si tiene formato "Artista - Titulo" o "Artista | Titulo"
      if (title.contains('-') || title.contains('|')) {
        final separator = title.contains('-') ? '-' : '|';
        final parts = title.split(separator);
        if (parts.length >= 2) {
           final splitArtist = _cleanArtist(parts[0]);
           final splitTitle = _cleanTitle(parts[1]);
           result = await _searchApi(trackName: splitTitle, artistName: splitArtist, targetSeconds: durationSecs);
           if (result != null) return result;
        }
      }

      // Intento 4: Crudo de YouTube como Track
      result = await _searchApi(trackName: title, artistName: '', targetSeconds: durationSecs);
      if (result != null) return result;

      // Intento 5: Busqueda flexible por keyword 'q'
      result = await _searchByKeyword(cleanTitle, targetSeconds: durationSecs);
      return result;

    } catch (e) {
      print('Error grave al buscar letras: $e');
      return null;
    }
  }

  // Busqueda flexible por keyword
  static Future<List<LrcLine>?> _searchByKeyword(String query, {int targetSeconds = 0}) async {
    if (query.isEmpty) return null;
    try {
      final url = Uri.parse('$_baseUrl/search?q=${Uri.encodeComponent(query)}');
      final response = await http.get(url, headers: {
        'User-Agent': 'MiControlRemoto (https://github.com/AndresBerre23/PlayAudioProject)'
      });
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return _seleccionarMejorResultado(data, targetSeconds);
      }
    } catch (_) {}
    return null;
  }

  // Llamada unificada a la API de LRCLIB
  static Future<List<LrcLine>?> _searchApi({required String trackName, required String artistName, int targetSeconds = 0}) async {
    if (trackName.isEmpty && artistName.isEmpty) return null;

    try {
      final queryParams = <String>[];
      if (trackName.isNotEmpty) queryParams.add('track_name=${Uri.encodeComponent(trackName)}');
      if (artistName.isNotEmpty) queryParams.add('artist_name=${Uri.encodeComponent(artistName)}');
      
      final url = Uri.parse('$_baseUrl/search?${queryParams.join('&')}');
      
      final response = await http.get(url, headers: {
        'User-Agent': 'MiControlRemoto (https://github.com/AndresBerre23/PlayAudioProject)'
      });

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return _seleccionarMejorResultado(data, targetSeconds);
      }
    } catch (_) {}
    return null;
  }

  // Seleccionar el mejor resultado de la API priorizando duracion y letras sincronizadas
  static List<LrcLine>? _seleccionarMejorResultado(List<dynamic> data, int targetSeconds) {
    if (data.isEmpty) return null;

    // Prioridad 1: Letra sincronizada con duracion que coincida
    if (targetSeconds > 0) {
      for (var track in data) {
        final syncedLyrics = track['syncedLyrics'];
        final durationApi = (track['duration'] as num?)?.toInt() ?? 0;
        if (syncedLyrics != null && syncedLyrics.toString().isNotEmpty && durationApi > 0) {
          if ((durationApi - targetSeconds).abs() <= 15) {
            return _parseLrc(syncedLyrics.toString());
          }
        }
      }
    }

    // Prioridad 2: Cualquier letra sincronizada (sin importar duracion)
    for (var track in data) {
      final syncedLyrics = track['syncedLyrics'];
      if (syncedLyrics != null && syncedLyrics.toString().isNotEmpty) {
        return _parseLrc(syncedLyrics.toString());
      }
    }

    // Prioridad 3: Letra plana como fallback
    for (var track in data) {
      final plainLyrics = track['plainLyrics'];
      if (plainLyrics != null && plainLyrics.toString().trim().isNotEmpty) {
        return _convertirLetraPlana(plainLyrics.toString(), targetSeconds);
      }
    }

    return null;
  }

  // Convertir letra plana a LrcLine con tiempos estimados
  static List<LrcLine> _convertirLetraPlana(String plainLyrics, int totalSeconds) {
    final lines = plainLyrics.split('\n').where((l) => l.trim().isNotEmpty).toList();
    if (lines.isEmpty) return [];

    final intervalMs = totalSeconds > 0
        ? (totalSeconds * 1000 ~/ lines.length)
        : 3000; // 3 segundos por linea si no hay duracion

    return List.generate(lines.length, (i) {
      return LrcLine(
        time: Duration(milliseconds: i * intervalMs),
        text: lines[i].trim(),
      );
    });
  }

  // Parsear formato LRC a lista de objetos LrcLine
  static List<LrcLine> _parseLrc(String lrcContent) {
    final lines = lrcContent.split('\n');
    final List<LrcLine> result = [];
    
    final timeExp = RegExp(r'\[(\d{2}):(\d{2})\.(\d{2,3})\]');

    for (var line in lines) {
      final match = timeExp.firstMatch(line);
      if (match != null) {
        final minutes = int.parse(match.group(1)!);
        final seconds = int.parse(match.group(2)!);
        String msString = match.group(3)!;
        if (msString.length == 2) msString += '0';
        final milliseconds = int.parse(msString);
        
        final time = Duration(
          minutes: minutes,
          seconds: seconds,
          milliseconds: milliseconds,
        );
        
        final text = line.substring(match.end).trim();
        result.add(LrcLine(time: time, text: text.isNotEmpty ? text : '...'));
      }
    }
    
    result.sort((a, b) => a.time.compareTo(b.time));
    return result;
  }

  // Limpiar titulo de basura de YouTube
  static String _cleanTitle(String title) {
    String cleaned = title;
    
    // Quitar todo lo que este entre (parentesis) y [corchetes]
    cleaned = cleaned.replaceAll(RegExp(r'\(.*?\)'), '');
    cleaned = cleaned.replaceAll(RegExp(r'\[.*?\]'), '');

    // Quitar patrones de "feat", "ft.", "prod" y todo lo que le sigue
    cleaned = cleaned.replaceAll(
      RegExp(r'(feat\.|ft\.|feat|ft|prod\.|prod by|prod)\s+.*$', caseSensitive: false), 
      ''
    );

    // Quitar etiquetas sueltas de YouTube
    final loosePatterns = [
      'official music video', 'official video', 'official audio',
      'lyrics video', 'lyric video', 'lyrics', 'lyric', 'audio',
      'video oficial', 'video musical',
    ];
    for (var p in loosePatterns) {
      cleaned = cleaned.replaceAll(RegExp(RegExp.escape(p), caseSensitive: false), '');
    }

    // Quitar caracteres basura y normalizar espacios
    cleaned = cleaned.replaceAll(RegExp(r'[\"*~]'), '');
    cleaned = cleaned.replaceAll(RegExp(r'\s+'), ' ');
    
    return cleaned.trim();
  }

  // Limpiar el artista
  static String _cleanArtist(String artist) {
    String cleaned = artist;
    cleaned = cleaned.replaceAll(RegExp(r'\s+-\s+topic', caseSensitive: false), '');
    cleaned = cleaned.replaceAll(RegExp(r'vevo', caseSensitive: false), '');
    return cleaned.trim();
  }
}
