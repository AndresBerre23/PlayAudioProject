import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart' as yt hide Playlist;
import '../providers/audio_provider.dart';
import '../models/track_info.dart';
import 'player_screen.dart';
import 'playlist_detail_screen.dart';
import 'dart:async';

class MusicScreen extends StatefulWidget {
  const MusicScreen({super.key});

  @override
  State<MusicScreen> createState() => _MusicScreenState();
}

class _MusicScreenState extends State<MusicScreen> {
  final TextEditingController _controladorBusqueda = TextEditingController();
  List<yt.Video> _resultadosBusqueda = [];
  String _tipoFiltro = 'Video';
  List<Playlist> _resultadosPlaylist = [];
  
  bool _estaCargando = false;
  Timer? _temporizadorEspera;
  bool _omitirLogin = false;

  void _alCambiarBusqueda(String query) {
    if (_temporizadorEspera?.isActive ?? false) _temporizadorEspera!.cancel();
    _temporizadorEspera = Timer(const Duration(milliseconds: 500), () {
      if (query.isNotEmpty) {
        _buscarVideos(query);
      }
    });
  }

  Future<void> _buscarVideos(String query) async {
    setState(() => _estaCargando = true);
    final audioProvider = Provider.of<AudioProvider>(context, listen: false);
    
    if (_tipoFiltro == 'Video') {
       final results = await audioProvider.searchVideos(query);
       if (mounted) {
         setState(() {
           _resultadosBusqueda = results;
           _resultadosPlaylist = [];
           _estaCargando = false;
         });
       }
    } else {
       final results = await audioProvider.searchPlaylists(query);
       if (mounted) {
         setState(() {
           _resultadosPlaylist = results;
           _resultadosBusqueda = [];
           _estaCargando = false;
         });
       }
    }
  }

  @override
  Widget build(BuildContext context) {
    final audioProvider = Provider.of<AudioProvider>(context);

    if (!audioProvider.isLoggedIn && !_omitirLogin) {
      return _construirPantallaDecision(context, audioProvider);
    }

    return _construirPantallaBusqueda(context, audioProvider);
  }

  Widget _construirPantallaDecision(BuildContext context, AudioProvider audioProvider) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F1A),
      body: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF0F0F1A), Color(0xFF1A1A2E), Color(0xFF0F0F1A)],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Align(
                  alignment: Alignment.topLeft,
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
                const Spacer(),
                Container(
                  width: 100, height: 100,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFF0000), Color(0xFFCC0000)],
                    ),
                    borderRadius: BorderRadius.circular(25),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.red.withOpacity(0.3),
                        blurRadius: 30,
                        spreadRadius: 5,
                      )
                    ],
                  ),
                  child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 60),
                ),
                const SizedBox(height: 30),
                Text(
                  'Música en YouTube',
                  style: GoogleFonts.orbitron(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40),
                  child: Text(
                    'Inicia sesión con tu cuenta de Google para ver recomendaciones personalizadas, o continua sin iniciar sesión.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.5),
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 50),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40),
                  child: SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.login, size: 22),
                      label: Text(
                        'INICIAR SESIÓN CON GOOGLE',
                        style: GoogleFonts.rajdhani(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          letterSpacing: 1,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF4285F4),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        elevation: 8,
                        shadowColor: const Color(0xFF4285F4).withOpacity(0.4),
                      ),
                      onPressed: () async {
                        await audioProvider.signInWithGoogle();
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40),
                  child: SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: OutlinedButton.icon(
                      icon: Icon(Icons.search, size: 22, color: Colors.white.withOpacity(0.7)),
                      label: Text(
                        'CONTINUAR SIN INICIAR SESIÓN',
                        style: GoogleFonts.rajdhani(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          letterSpacing: 1,
                          color: Colors.white.withOpacity(0.7),
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Colors.white.withOpacity(0.2)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: () {
                        setState(() {
                          _omitirLogin = true;
                        });
                      },
                    ),
                  ),
                ),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.only(bottom: 30),
                  child: Text(
                    'Solo se accede a datos publicos de YouTube',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.2),
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirPantallaBusqueda(BuildContext context, AudioProvider audioProvider) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F1A),
      appBar: AppBar(
        title: Text(audioProvider.isLocalMode ? 'Este dispositivo' : 'Música Remota', style: GoogleFonts.orbitron(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: audioProvider.isConnected && !audioProvider.isLocalMode
            ? IconButton(
                icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
                onPressed: () {
                  showDialog(context: context, builder: (_) => AlertDialog(
                    backgroundColor: const Color(0xFF1A1A2E),
                    title: const Text('Cambiar dispositivo', style: TextStyle(color: Colors.white)),
                    content: const Text('¿Qué quieres hacer?', style: TextStyle(color: Colors.white70)),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Seguir conectado al PC'),
                      ),
                      TextButton(
                        onPressed: () {
                          audioProvider.disableLocalMode();
                          Navigator.pop(context);
                        },
                        child: const Text('Volver al inicio', style: TextStyle(color: Colors.orange)),
                      ),
                    ],
                  ));
                },
              )
            : null,
        actions: [
          if (audioProvider.isConnected)
            IconButton(
              icon: Icon(
                audioProvider.isLocalMode ? Icons.computer : Icons.phone_android,
                color: audioProvider.isLocalMode ? const Color(0xFF00C6FF) : Colors.white,
              ),
              tooltip: audioProvider.isLocalMode ? 'Conectar al PC' : 'Este dispositivo',
              onPressed: () {
                if (audioProvider.isLocalMode) {
                  audioProvider.disableLocalMode();
                } else {
                  showDialog(context: context, builder: (_) => AlertDialog(
                    backgroundColor: const Color(0xFF1A1A2E),
                    title: const Text('Este dispositivo', style: TextStyle(color: Colors.white)),
                    content: const Text('¿Reproducir localmente en el móvil?\n\nSe desconectará del PC.', style: TextStyle(color: Colors.white70)),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
                      TextButton(
                        onPressed: () {
                          Navigator.pop(context);
                          audioProvider.disableLocalMode();
                          audioProvider.enableLocalMode();
                        },
                        child: const Text('Sí, reproducir aquí', style: TextStyle(color: Color(0xFF00C6FF))),
                      ),
                    ],
                  ));
                }
              },
            ),
          if (audioProvider.isLoggedIn)
            IconButton(
              icon: audioProvider.userAvatar.isNotEmpty
                  ? CircleAvatar(backgroundImage: NetworkImage(audioProvider.userAvatar), radius: 15)
                  : const CircleAvatar(radius: 15, child: Icon(Icons.person, size: 18)),
              onPressed: () {
                showDialog(context: context, builder: (_) => AlertDialog(
                  backgroundColor: const Color(0xFF1A1A2E),
                  title: const Text('Cerrar Sesión', style: TextStyle(color: Colors.white)),
                  content: Text('¿Desconectar de ${audioProvider.userName}?', style: const TextStyle(color: Colors.white70)),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
                    TextButton(onPressed: () {
                      audioProvider.signOut();
                      Navigator.pop(context);
                    }, child: const Text('Salir', style: TextStyle(color: Colors.redAccent)))
                  ],
                ));
              },
            )
          else
            IconButton(
              icon: const Icon(Icons.person_outline, color: Colors.white54),
              onPressed: () {
                setState(() {
                  _omitirLogin = false;
                });
              },
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: TextField(
                  controller: _controladorBusqueda,
                  onChanged: (val) {
                     _alCambiarBusqueda(val);
                     setState(() {});
                  },
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Buscar en YouTube...',
                    hintStyle: TextStyle(color: Colors.white.withOpacity(0.5)),
                    prefixIcon: const Icon(Icons.search, color: Color(0xFF00C6FF)),
                    filled: true,
                    fillColor: Colors.white.withOpacity(0.05),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Row(
                  children: [
                    _construirFiltroChip('Video', Icons.movie),
                    const SizedBox(width: 8),
                    _construirFiltroChip('Playlist', Icons.playlist_play),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1A2E),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: Colors.white.withOpacity(0.05)),
                ),
                child: Theme(
                  data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    collapsedIconColor: Colors.white38,
                    iconColor: const Color(0xFF00C6FF),
                    title: Row(
                      children: [
                        const Icon(Icons.volume_up, color: Color(0xFF00FF88), size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text('Volumen', style: GoogleFonts.rajdhani(color: Colors.white, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
                        ),
                        Text(
                          'PC ${audioProvider.volume.toInt()}% | YT ${audioProvider.musicVolume.toInt()}%',
                          style: const TextStyle(color: Colors.white38, fontSize: 11),
                        ),
                      ],
                    ),
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Sistema PC', style: GoogleFonts.rajdhani(color: Colors.white)),
                          Text('${audioProvider.volume.toInt()}%', style: const TextStyle(color: Color(0xFF00FF88))),
                        ],
                      ),
                      Slider(
                        value: audioProvider.volume, min: 0, max: 100,
                        activeColor: const Color(0xFF00FF88),
                        inactiveColor: Colors.white.withOpacity(0.1),
                        onChanged: (val) => audioProvider.setVolume(val),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('YouTube', style: GoogleFonts.rajdhani(color: Colors.white)),
                          Text('${audioProvider.musicVolume.toInt()}%', style: const TextStyle(color: Color(0xFF00C6FF))),
                        ],
                      ),
                      Slider(
                        value: audioProvider.musicVolume, min: 0, max: 100,
                        activeColor: const Color(0xFF00C6FF),
                        inactiveColor: Colors.white.withOpacity(0.1),
                        onChanged: (val) => audioProvider.setMusicVolume(val),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // Secciones de contenido cuando no hay búsqueda
              if (_controladorBusqueda.text.isEmpty)
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth;
                      // Ancho de tarjeta: ~35% del ancho disponible para mostrar ~3 tarjetas
                      final cardWidth = (width - 48) / 2.8;
                      final cardHeight = cardWidth + 55;
                      
                      return ListView(
                        children: [
                          // Más escuchadas
                          if (audioProvider.masEscuchadas.isNotEmpty) ...[
                            _construirTituloSeccion('Más escuchadas', Icons.trending_up, const Color(0xFF00FF88)),
                            SizedBox(
                              height: cardHeight,
                              child: ListView.builder(
                                scrollDirection: Axis.horizontal,
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                itemCount: audioProvider.masEscuchadas.length.clamp(0, 10),
                                itemBuilder: (context, index) {
                                  final track = audioProvider.masEscuchadas[index];
                                  return _construirTarjetaHorizontal(
                                    thumbnail: track.thumbnailUrl,
                                    title: track.title,
                                    subtitle: track.author,
                                    cardWidth: cardWidth,
                                    onTap: () {
                                      audioProvider.playTrack(track);
                                      Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerScreen(initialVideoId: track.videoId)));
                                    },
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],

                          // Recientes
                          if (audioProvider.recientes.isNotEmpty) ...[
                            _construirTituloSeccion('Reproducidas recientemente', Icons.history, const Color(0xFFFFD700)),
                            SizedBox(
                              height: cardHeight,
                              child: ListView.builder(
                                scrollDirection: Axis.horizontal,
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                itemCount: audioProvider.recientes.length.clamp(0, 10),
                                itemBuilder: (context, index) {
                                  final track = audioProvider.recientes[index];
                                  return _construirTarjetaHorizontal(
                                    thumbnail: track.thumbnailUrl,
                                    title: track.title,
                                    subtitle: track.author,
                                    cardWidth: cardWidth,
                                    onTap: () {
                                      audioProvider.playTrack(track);
                                      Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerScreen(initialVideoId: track.videoId)));
                                    },
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],

                          // Me gusta
                          if (audioProvider.isLoggedIn && audioProvider.likedVideos.isNotEmpty) ...[
                            _construirTituloSeccion('Me gusta', Icons.favorite, const Color(0xFFFF6B9D)),
                            SizedBox(
                              height: cardHeight,
                              child: ListView.builder(
                                scrollDirection: Axis.horizontal,
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                itemCount: audioProvider.likedVideos.length.clamp(0, 10),
                                itemBuilder: (context, index) {
                                  final video = audioProvider.likedVideos[index];
                                  final track = TrackInfo.desdeRecomendacion(video);
                                  return _construirTarjetaHorizontal(
                                    thumbnail: video['thumbnail'] ?? '',
                                    title: video['title'] ?? '',
                                    subtitle: video['channel'] ?? '',
                                    cardWidth: cardWidth,
                                    onTap: () {
                                      audioProvider.playTrack(track);
                                      Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerScreen(initialVideoId: track.videoId)));
                                    },
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],

                          // Recomendado para ti
                          if (audioProvider.isLoggedIn && audioProvider.recommendedVideos.isNotEmpty) ...[
                            _construirTituloSeccion('Recomendado para ti', Icons.auto_awesome, const Color(0xFF00C6FF)),
                            SizedBox(
                              height: cardHeight,
                              child: ListView.builder(
                                scrollDirection: Axis.horizontal,
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                itemCount: audioProvider.recommendedVideos.length.clamp(0, 10),
                                itemBuilder: (context, index) {
                                  final video = audioProvider.recommendedVideos[index];
                                  final track = TrackInfo.desdeRecomendacion(video);
                                  return _construirTarjetaHorizontal(
                                    thumbnail: video['thumbnail'] ?? '',
                                    title: video['title'] ?? '',
                                    subtitle: video['channel'] ?? '',
                                    cardWidth: cardWidth,
                                    onTap: () {
                                      audioProvider.playTrack(track);
                                      Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerScreen(initialVideoId: track.videoId)));
                                    },
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],

                          // Mensaje si no hay nada
                          if (audioProvider.masEscuchadas.isEmpty && 
                              audioProvider.recientes.isEmpty && 
                              (audioProvider.likedVideos.isEmpty || !audioProvider.isLoggedIn) &&
                              (audioProvider.recommendedVideos.isEmpty || !audioProvider.isLoggedIn))
                            Padding(
                              padding: const EdgeInsets.all(40),
                              child: Column(
                                children: [
                                  Icon(Icons.music_note, color: Colors.white.withOpacity(0.2), size: 60),
                                  const SizedBox(height: 16),
                                  Text(
                                    audioProvider.isLoggedIn 
                                        ? '¡Reproduce algunas canciones!'
                                        : 'Inicia sesión para ver recomendaciones.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 14),
                                  ),
                                ],
                              ),
                            ),

                          const SizedBox(height: 80),
                        ],
                      );
                    },
                  ),
                ),
              if (_controladorBusqueda.text.isNotEmpty)
                Expanded(
                  child: _estaCargando
                      ? const Center(child: CircularProgressIndicator(color: Color(0xFF00C6FF)))
                      : _tipoFiltro == 'Video' 
                        ? ListView.builder(
                            itemCount: _resultadosBusqueda.length,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            itemBuilder: (context, index) {
                              return _construirResultadoVideo(_resultadosBusqueda[index], audioProvider);
                            },
                          )
                        : ListView.builder(
                            itemCount: _resultadosPlaylist.length,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            itemBuilder: (context, index) {
                              return _construirResultadoPlaylist(_resultadosPlaylist[index]);
                            },
                          ),
                ),
            ],
          ),
          if (audioProvider.isConnected)
            Positioned(
              right: 16, bottom: 16,
              child: FloatingActionButton(
                heroTag: 'irAlReproductor',
                backgroundColor: const Color(0xFF00C6FF),
                onPressed: () { Navigator.push(context, MaterialPageRoute(builder: (_) => const PlayerScreen())); },
                child: const Icon(Icons.music_note, color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }

  Widget _construirFiltroChip(String label, IconData icon) {
     final isSelected = _tipoFiltro == label;
     return FilterChip(
        label: Text(label),
        avatar: Icon(icon, size: 16, color: isSelected ? Colors.black : Colors.white),
        selected: isSelected,
        onSelected: (bool selected) {
           if (selected) {
              setState(() {
                _tipoFiltro = label;
                if (_controladorBusqueda.text.isNotEmpty) _buscarVideos(_controladorBusqueda.text);
              });
           }
        },
        backgroundColor: Colors.white.withOpacity(0.05),
        selectedColor: const Color(0xFF00C6FF),
        checkmarkColor: Colors.black,
        labelStyle: TextStyle(color: isSelected ? Colors.black : Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide.none),
        padding: const EdgeInsets.symmetric(horizontal: 4),
     );
  }

  Widget _construirResultadoPlaylist(Playlist playlist) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: InkWell(
        onTap: () {
           Navigator.push(context, MaterialPageRoute(
              builder: (_) => PlaylistDetailScreen(playlist: playlist)
           ));
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                   width: 60, height: 60,
                   child: Image.network(playlist.thumbnailUrl, fit: BoxFit.cover,
                      errorBuilder: (_,__,___) => Container(color: Colors.grey[900]),
                   ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(playlist.title,
                      maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.rajdhani(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(playlist.author,
                      style: const TextStyle(color: Color(0xFFFF6B9D), fontSize: 12),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios, color: Colors.white24, size: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _construirResultadoVideo(yt.Video video, AudioProvider audioProvider) {
    final track = TrackInfo.desdeVideo(
      videoId: video.id.value,
      title: video.title,
      author: video.author,
      thumbnailUrl: video.thumbnails.mediumResUrl,
    );
    return _construirTarjetaMusica(
      thumbnail: video.thumbnails.mediumResUrl,
      title: video.title,
      subtitle: video.author,
      track: track,
      audioProvider: audioProvider,
    );
  }

  Widget _construirTarjetaMusica({
    required String thumbnail,
    required String title,
    required String subtitle,
    required TrackInfo track,
    required AudioProvider audioProvider,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 60, height: 60,
                child: thumbnail.isNotEmpty
                    ? Image.network(thumbnail, fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          color: const Color(0xFF1A1A2E),
                          child: const Icon(Icons.music_note, color: Colors.white38),
                        ),
                      )
                    : Container(
                        color: const Color(0xFF1A1A2E),
                        child: const Icon(Icons.music_note, color: Colors.white38),
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                    maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.rajdhani(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle,
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            _construirBotonAccion(
              icono: Icons.play_circle_filled,
              color: const Color(0xFF00C6FF),
              tooltip: 'Reproducir',
              onTap: () {
                audioProvider.playTrack(track);
                Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerScreen(initialVideoId: track.videoId)));
              },
            ),
            const SizedBox(width: 4),
            _construirBotonAccion(
              icono: Icons.playlist_add,
              color: const Color(0xFFFF6B9D),
              tooltip: 'Agregar a cola',
              onTap: () {
                audioProvider.addToQueue(track);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Agregado a la cola: ${track.title}'),
                    backgroundColor: const Color(0xFF00C6FF),
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _construirBotonAccion({
    required IconData icono,
    required Color color,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Tooltip(
        message: tooltip,
        child: Container(
          width: 36, height: 36,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withOpacity(0.15),
          ),
          child: Icon(icono, color: color, size: 20),
        ),
      ),
    );
  }

  // Título de sección con icono y color
  Widget _construirTituloSeccion(String title, IconData icon, Color color) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Text(
            title,
            style: GoogleFonts.rajdhani(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // Tarjeta horizontal para las secciones
  Widget _construirTarjetaHorizontal({
    required String thumbnail,
    required String title,
    required String subtitle,
    required double cardWidth,
    required VoidCallback onTap,
  }) {
    final imageSize = cardWidth - 10;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: cardWidth,
        margin: const EdgeInsets.only(right: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: imageSize,
                height: imageSize,
                child: thumbnail.isNotEmpty
                    ? Image.network(thumbnail, fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          color: const Color(0xFF1A1A2E),
                          child: const Icon(Icons.music_note, color: Colors.white38),
                        ),
                      )
                    : Container(
                        color: const Color(0xFF1A1A2E),
                        child: const Icon(Icons.music_note, color: Colors.white38),
                      ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.rajdhani(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withOpacity(0.5),
                fontSize: 9,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
