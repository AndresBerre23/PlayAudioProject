import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/audio_provider.dart';
import '../models/track_info.dart';
import 'player_screen.dart';

class PlaylistDetailScreen extends StatefulWidget {
  final Playlist playlist;

  const PlaylistDetailScreen({super.key, required this.playlist});

  @override
  State<PlaylistDetailScreen> createState() => _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends State<PlaylistDetailScreen> {
  List<TrackInfo> _tracks = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTracks();
  }

  Future<void> _loadTracks() async {
    final provider = Provider.of<AudioProvider>(context, listen: false);
    final tracks = await provider.getPlaylistVideos(widget.playlist.id);
    if (mounted) {
      setState(() {
        _tracks = tracks;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<AudioProvider>(context);
    
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F1A),
      body: CustomScrollView(
        slivers: [
          // AppBar con imagen borrosa
          SliverAppBar(
            expandedHeight: 250,
            pinned: true,
            backgroundColor: const Color(0xFF0F0F1A),
            flexibleSpace: FlexibleSpaceBar(
              title: Text(widget.playlist.title,
                style: GoogleFonts.rajdhani(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  shadows: [const Shadow(color: Colors.black, blurRadius: 10)],
                ),
              ),
              background: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    widget.playlist.thumbnailUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_,__,___) => Container(color: Colors.grey[900]),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          const Color(0xFF0F0F1A).withOpacity(0.8),
                          const Color(0xFF0F0F1A),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          
          // Botones de accion
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                   Expanded(
                     child: ElevatedButton.icon(
                       icon: const Icon(Icons.play_arrow),
                       label: const Text('Reproducir Todo'),
                       style: ElevatedButton.styleFrom(
                         backgroundColor: const Color(0xFF00C6FF),
                         foregroundColor: Colors.white,
                         padding: const EdgeInsets.symmetric(vertical: 12),
                       ),
                        onPressed: _tracks.isEmpty ? null : () {
                           provider.playPlaylist(_tracks);
                           if (_tracks.isNotEmpty) {
                             Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerScreen(initialVideoId: _tracks.first.videoId)));
                           }
                        },
                     ),
                   ),
                   const SizedBox(width: 12),
                   Expanded(
                     child: OutlinedButton.icon(
                       icon: const Icon(Icons.playlist_add),
                       label: const Text('Añadir a Cola'),
                       style: OutlinedButton.styleFrom(
                         foregroundColor: const Color(0xFFFF6B9D),
                         side: const BorderSide(color: Color(0xFFFF6B9D)),
                         padding: const EdgeInsets.symmetric(vertical: 12),
                       ),
                       onPressed: _tracks.isEmpty ? null : () {
                          provider.addPlaylistToQueue(_tracks);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Playlist añadida a la cola'), backgroundColor: Color(0xFFFF6B9D)),
                          );
                       },
                     ),
                   ),
                ],
              ),
            ),
          ),

          // Lista de canciones
          if (_isLoading)
             const SliverFillRemaining(
               child: Center(child: CircularProgressIndicator(color: Color(0xFF00C6FF))),
             )
          else if (_tracks.isEmpty)
             const SliverFillRemaining(
               child: Center(child: Text('No se pudieron cargar las canciones', style: TextStyle(color: Colors.white54))),
             )
          else
             SliverList(
               delegate: SliverChildBuilderDelegate(
                 (context, index) {
                   final track = _tracks[index];
                   return ListTile(
                     leading: ClipRRect(
                       borderRadius: BorderRadius.circular(4),
                       child: Image.network(track.thumbnailUrl, width: 50, height: 50, fit: BoxFit.cover,
                         errorBuilder: (_,__,___) => Container(color: Colors.grey[900], width: 50, height: 50),
                       ),
                     ),
                     title: Text(track.title, style: const TextStyle(color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                     subtitle: Text(track.author, style: const TextStyle(color: Colors.white54), maxLines: 1, overflow: TextOverflow.ellipsis),
                     trailing: IconButton(
                       icon: const Icon(Icons.add_circle_outline, color: Color(0xFFFF6B9D)),
                       onPressed: () {
                         provider.addToQueue(track);
                         ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Añadido: ${track.title}'), duration: const Duration(seconds: 1)),
                         );
                       },
                     ),
                      onTap: () {
                         // Reproducir esta cancion y poner el resto de la playlist en cola?
                         // O solo esta? Comportamiento estandar: Tocar cancion en playlist reproduce esa y sigue con las demas.
                         // Para simplificar: Añadimos toda la playlist a la cola (si no esta) y saltamos a este track?
                         // Mejor: Reproducir track directo.
                         provider.playTrack(track);
                         Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerScreen(initialVideoId: track.videoId)));
                      },
                   );
                 },
                 childCount: _tracks.length,
               ),
             ),
             
          const SliverPadding(padding: EdgeInsets.only(bottom: 40)),
        ],
      ),
    );
  }
}
