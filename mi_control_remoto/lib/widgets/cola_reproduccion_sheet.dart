import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/audio_provider.dart';
import '../models/track_info.dart';

// Bottom sheet que muestra la cola de reproduccion y sugeridas
class ColaReproduccionSheet extends StatelessWidget {
  const ColaReproduccionSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AudioProvider>(
      builder: (context, provider, _) {
        final queue = provider.queue;
        final currentIdx = provider.currentIndex;
        final sugeridas = provider.suggestedTracks;

        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          minChildSize: 0.3,
          maxChildSize: 0.9,
          expand: false,
          builder: (_, scrollController) {
            return Column(
              children: [
                // Handle
                const SizedBox(height: 12),
                Container(
                  width: 40, height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 16),
                // Titulo
                Text(
                  'Cola de Reproduccion',
                  style: GoogleFonts.rajdhani(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                // Toggle autoplay sugeridas
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.auto_awesome,
                        color: provider.autoplaySugeridas
                            ? const Color(0xFFFF6B9D)
                            : Colors.white24,
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Text('Autoplay sugeridas',
                        style: TextStyle(
                          color: provider.autoplaySugeridas
                              ? const Color(0xFFFF6B9D)
                              : Colors.white38,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 28,
                        child: Switch(
                          value: provider.autoplaySugeridas,
                          onChanged: (_) => provider.toggleAutoplaySugeridas(),
                          activeColor: const Color(0xFFFF6B9D),
                          inactiveThumbColor: Colors.white24,
                          inactiveTrackColor: Colors.white12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(color: Colors.white12),
                // Lista combinada: cola + sugeridas
                Expanded(
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      // Cola del usuario
                      if (queue.isNotEmpty) ...[
                        _buildSeccionTitulo('En cola', Icons.queue_music, const Color(0xFF00C6FF)),
                        const SizedBox(height: 8),
                        ...List.generate(queue.length, (index) {
                          return _buildTrackTile(
                            track: queue[index],
                            estaReproduciendo: index == currentIdx,
                            onTap: () {
                              if (index != currentIdx) provider.playTrack(queue[index]);
                            },
                            trailing: index == currentIdx
                                ? const Icon(Icons.equalizer, color: Color(0xFF00C6FF), size: 20)
                                : IconButton(
                                    icon: const Icon(Icons.close, color: Colors.white24, size: 18),
                                    onPressed: () => provider.removeFromQueue(index),
                                  ),
                          );
                        }),
                      ],
                      if (queue.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Center(
                            child: Text('La cola esta vacia',
                              style: TextStyle(color: Colors.white38),
                            ),
                          ),
                        ),
                      // Seccion Recomendadas
                      const SizedBox(height: 16),
                      _buildSeccionTitulo('Recomendadas', Icons.auto_awesome, const Color(0xFFFF6B9D)),
                      const SizedBox(height: 4),
                      Text(
                        provider.autoplaySugeridas
                            ? 'Se reproduciran al terminar la cola'
                            : 'Activa autoplay para reproducir automaticamente',
                        style: const TextStyle(color: Colors.white24, fontSize: 11),
                      ),
                      const SizedBox(height: 8),
                      if (provider.fetchingSugeridas)
                        const Padding(
                          padding: EdgeInsets.all(20),
                          child: Center(
                            child: SizedBox(
                              width: 24, height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFFFF6B9D),
                              ),
                            ),
                          ),
                        ),
                      if (!provider.fetchingSugeridas && sugeridas.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Center(
                            child: Text('Sin sugerencias aun',
                              style: TextStyle(color: Colors.white38),
                            ),
                          ),
                        ),
                      ...sugeridas.map((track) {
                        return _buildTrackTile(
                          track: track,
                          estaReproduciendo: false,
                          colorAccent: const Color(0xFFFF6B9D),
                          onTap: () => provider.playTrack(track),
                          trailing: IconButton(
                            icon: const Icon(Icons.add_circle_outline, color: Color(0xFFFF6B9D), size: 22),
                            onPressed: () => provider.addToQueue(track),
                          ),
                        );
                      }),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // Titulo de seccion
  Widget _buildSeccionTitulo(String titulo, IconData icono, Color color) {
    return Row(
      children: [
        Icon(icono, color: color, size: 18),
        const SizedBox(width: 8),
        Text(titulo,
          style: GoogleFonts.rajdhani(
            color: color,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  // Tile reutilizable para tracks
  Widget _buildTrackTile({
    required TrackInfo track,
    required bool estaReproduciendo,
    required VoidCallback onTap,
    Widget? trailing,
    Color colorAccent = const Color(0xFF00C6FF),
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: estaReproduciendo
            ? colorAccent.withOpacity(0.1)
            : Colors.white.withOpacity(0.03),
        borderRadius: BorderRadius.circular(12),
        border: estaReproduciendo
            ? Border.all(color: colorAccent.withOpacity(0.3))
            : Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: ListTile(
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: 50, height: 50,
            child: track.thumbnailUrl.isNotEmpty
                ? Image.network(
                    track.thumbnailUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _buildPlaceholder(),
                  )
                : _buildPlaceholder(),
          ),
        ),
        title: Text(
          track.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.rajdhani(
            color: estaReproduciendo ? colorAccent : Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(
          track.author,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: estaReproduciendo
                ? colorAccent.withOpacity(0.6)
                : Colors.white38,
            fontSize: 12,
          ),
        ),
        trailing: trailing,
        onTap: onTap,
      ),
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      color: const Color(0xFF1A1A2E),
      child: const Icon(Icons.music_note, color: Colors.white38),
    );
  }
}
