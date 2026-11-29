// Compara clientes de youtube_explode_dart frente al 403 de googlevideo.
// Para cada video y cliente: pide el manifest, elige el audio mp4 de más bitrate
// (pista original) y pide 256 KB al inicio, a la mitad y al final del archivo.
// Si el cliente ofrece HLS de audio, pide la lista m3u8 y un segmento de la mitad.
// Uso: dart run bin/clientes.dart <videoId> [<videoId> ...]
import 'dart:io';

import 'package:youtube_explode_dart/youtube_explode_dart.dart';

const uaAndroid =
    'com.google.android.youtube/20.10.38 (Linux; U; Android 11) gzip';

String? uaDe(YoutubeApiClient c) {
  final client = (c.payload['context'] as Map?)?['client'] as Map?;
  return client?['userAgent'] as String?;
}

Future<int> pedir(Uri url, {String? rango, String? ua}) async {
  final http = HttpClient();
  try {
    var destino = url;
    for (var i = 0; i < 5; i++) {
      final req = await http.getUrl(destino);
      req.followRedirects = false;
      if (rango != null) req.headers.set(HttpHeaders.rangeHeader, rango);
      if (ua != null) req.headers.set(HttpHeaders.userAgentHeader, ua);
      final res = await req.close();
      final location = res.headers.value(HttpHeaders.locationHeader);
      await res.drain<void>();
      if (!res.isRedirect || location == null) return res.statusCode;
      destino = destino.resolve(location);
    }
    return -1;
  } finally {
    http.close(force: true);
  }
}

Future<String> leerTexto(Uri url, String? ua) async {
  final http = HttpClient();
  try {
    final req = await http.getUrl(url);
    if (ua != null) req.headers.set(HttpHeaders.userAgentHeader, ua);
    final res = await req.close();
    final cuerpo = await res.transform(const SystemEncoding().decoder).join();
    return res.statusCode == 200 ? cuerpo : 'HTTP ${res.statusCode}';
  } finally {
    http.close(force: true);
  }
}

Future<void> main(List<String> videos) async {
  final yt = YoutubeExplode();
  final clientes = <String, YoutubeApiClient>{
    'androidSdkless': YoutubeApiClient.androidSdkless,
    'android': YoutubeApiClient.android,
    'androidVr': YoutubeApiClient.androidVr,
    'ios': YoutubeApiClient.ios,
    'safari': YoutubeApiClient.safari,
    'mweb': YoutubeApiClient.mweb,
    'tvSimplyEmbedded': YoutubeApiClient.tvSimplyEmbedded,
  };
  for (final videoId in videos) {
    print('== $videoId');
    for (final e in clientes.entries) {
      final ua = uaDe(e.value) ?? uaAndroid;
      try {
        final manifest = await yt.videos.streamsClient
            .getManifest(videoId, ytClients: [e.value]);
        final partes = <String>[];
        final mp4 = manifest.audioOnly
            .where((s) => s.container.name == 'mp4')
            .where((s) => s.audioTrack == null || s.audioTrack!.audioIsDefault)
            .toList();
        if (mp4.isNotEmpty) {
          final s = mp4.sortByBitrate().first;
          final total = s.size.totalBytes;
          const k = 256 * 1024;
          final mitad = total ~/ 2;
          final ini = await pedir(s.url, rango: 'bytes=0-${k - 1}', ua: ua);
          final med = await pedir(s.url, rango: 'bytes=$mitad-${mitad + k - 1}', ua: ua);
          final fin = await pedir(s.url, rango: 'bytes=${total - k}-${total - 1}', ua: ua);
          partes.add('mp4 itag ${s.tag}: inicio $ini, mitad $med, final $fin');
        } else {
          partes.add('sin audio mp4');
        }
        final hlsAudio = manifest.streams.whereType<HlsAudioStreamInfo>().toList();
        if (hlsAudio.isNotEmpty) {
          final h = hlsAudio.first;
          final lista = await leerTexto(h.url, ua);
          if (lista.startsWith('HTTP')) {
            partes.add('HLS audio: lista $lista');
          } else {
            final segmentos = lista
                .split('\n')
                .map((l) => l.trim())
                .where((l) => l.isNotEmpty && !l.startsWith('#'))
                .toList();
            final medio = segmentos.isEmpty ? null : h.url.resolve(segmentos[segmentos.length ~/ 2]);
            final st = medio == null ? 'sin segmentos' : '${await pedir(medio, ua: ua)}';
            partes.add('HLS audio: ${segmentos.length} segmentos, segmento de la mitad $st');
          }
        }
        print('  ${e.key}: ${partes.join(' | ')}');
      } catch (err) {
        print('  ${e.key}: manifest falla: ${err.toString().split('\n').first}');
      }
    }
  }
  yt.close();
}
