import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import '../providers/audio_provider.dart';
import '../models/track_info.dart';
import 'player_screen.dart';
import 'dart:async';

class MusicScreen extends StatefulWidget {
  const MusicScreen({super.key});

  @override
  State<MusicScreen> createState() => _MusicScreenState();
}

class _MusicScreenState extends State<MusicScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<Video> _searchResults = [];
  bool _isLoading = false;
  Timer? _debounce;
  // Controla si el usuario ya paso la pantalla de decision
  bool _skipLogin = false;

  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (query.isNotEmpty) {
        _buscarVideos(query);
      }
    });
  }


  Future<void> _buscarVideos(String query) async {
    setState(() => _isLoading = true);
    final audioProvider = Provider.of<AudioProvider>(context, listen: false);
    final results = await audioProvider.searchVideos(query);
    if (mounted) {
      setState(() {
        _searchResults = results;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final audioProvider = Provider.of<AudioProvider>(context);

    // Si no ha iniciado sesion y no ha decidido saltar, mostrar pantalla de decision
    if (!audioProvider.isLoggedIn && !_skipLogin) {
      return _buildPantallaDecision(context, audioProvider);
    }

    return _buildPantallaBusqueda(context, audioProvider);
  }

  // Pantalla de decision: Login o Continuar sin inicio
  Widget _buildPantallaDecision(BuildContext context, AudioProvider audioProvider) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F1A),
      body: Stack(
        children: [
          // Fondo gradiente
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
                // Boton volver
                Align(
                  alignment: Alignment.topLeft,
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
                const Spacer(),
                // Icono grande de YouTube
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
                // Boton Iniciar Sesion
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
                        // Si se logueo, se reconstruira y mostrara la pantalla de busqueda
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // Boton Continuar sin inicio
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
                          _skipLogin = true;
                        });
                      },
                    ),
                  ),
                ),
                const Spacer(),
                // Texto informativo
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

  // Pantalla principal de busqueda de musica
  Widget _buildPantallaBusqueda(BuildContext context, AudioProvider audioProvider) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F1A),
      appBar: AppBar(
        title: Text('Música Remota', style: GoogleFonts.orbitron(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        actions: [
          // Boton Login/Perfil en la AppBar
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
                  _skipLogin = false; // Volver a pantalla de decision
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
              // Buscador
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: TextField(
                  controller: _searchController,
                  onChanged: (val) {
                     _onSearchChanged(val);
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

              // Panel de volumen colapsable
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
                        Text('Volumen', style: GoogleFonts.rajdhani(color: Colors.white, fontWeight: FontWeight.bold)),
                        const Spacer(),
                        // Indicador compacto de valores
                        Text(
                          'PC ${audioProvider.volume.toInt()}% | YT ${audioProvider.musicVolume.toInt()}%',
                          style: const TextStyle(color: Colors.white38, fontSize: 11),
                        ),
                      ],
                    ),
                    children: [
                      // Volumen Sistema PC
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
                      // Volumen YouTube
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
              
              // Seccion Recomendados (Solo si search vacio y logueado)
              if (_searchController.text.isEmpty && audioProvider.isLoggedIn && audioProvider.recommendedVideos.isNotEmpty)
                 Expanded(
                   child: Column(
                     crossAxisAlignment: CrossAxisAlignment.start,
                     children: [
                       Padding(
                         padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                         child: Text('Recomendado para ti', style: GoogleFonts.rajdhani(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                       ),
                       Expanded(
                         child: ListView.builder(
                           itemCount: audioProvider.recommendedVideos.length,
                           padding: const EdgeInsets.symmetric(horizontal: 16),
                           itemBuilder: (context, index) {
                             final video = audioProvider.recommendedVideos[index];
                             return _buildVideoRecomendado(video, audioProvider);
                           },
                         ),
                       ),
                     ],
                   ),
                 ),

              // Lista de Resultados de Busqueda
              if (_searchController.text.isNotEmpty)
                Expanded(
                  child: _isLoading
                      ? const Center(child: CircularProgressIndicator(color: Color(0xFF00C6FF)))
                      : ListView.builder(
                          itemCount: _searchResults.length,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemBuilder: (context, index) {
                            final video = _searchResults[index];
                            return _buildVideoResultado(video, audioProvider);
                          },
                        ),
                ),
            ],
          ),
          // Boton flotante para ir al reproductor
          if (audioProvider.isConnected)
            Positioned(
              right: 16,
              bottom: 16,
              child: FloatingActionButton(
                heroTag: 'irAlReproductor',
                backgroundColor: const Color(0xFF00C6FF),
                onPressed: () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const PlayerScreen()));
                },
                child: const Icon(Icons.music_note, color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }

  // Widget para video recomendado
  Widget _buildVideoRecomendado(Map<String, String> video, AudioProvider audioProvider) {
    final track = TrackInfo.desdeRecomendacion(video);
    return _buildTarjetaMusica(
      thumbnail: video['thumbnail'] ?? '',
      title: video['title'] ?? '',
      subtitle: video['channel'] ?? '',
      track: track,
      audioProvider: audioProvider,
    );
  }

  // Widget para video de resultado de busqueda
  Widget _buildVideoResultado(Video video, AudioProvider audioProvider) {
    final track = TrackInfo.desdeVideo(
      videoId: video.id.value,
      title: video.title,
      author: video.author,
      thumbnailUrl: video.thumbnails.mediumResUrl,
    );
    return _buildTarjetaMusica(
      thumbnail: video.thumbnails.mediumResUrl,
      title: video.title,
      subtitle: video.author,
      track: track,
      audioProvider: audioProvider,
    );
  }

  // Tarjeta reutilizable con botones directos
  Widget _buildTarjetaMusica({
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
            // Thumbnail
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
            // Info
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
            // Boton reproducir ahora
            _buildBotonAccion(
              icono: Icons.play_circle_filled,
              color: const Color(0xFF00C6FF),
              tooltip: 'Reproducir',
              onTap: () {
                audioProvider.playTrack(track);
                Navigator.push(context, MaterialPageRoute(builder: (_) => const PlayerScreen()));
              },
            ),
            const SizedBox(width: 4),
            // Boton agregar a cola
            _buildBotonAccion(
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

  // Boton circular compacto
  Widget _buildBotonAccion({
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
}

