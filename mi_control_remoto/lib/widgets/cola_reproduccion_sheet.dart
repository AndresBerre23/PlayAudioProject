import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/audio_provider.dart';

// Bottom sheet que muestra la cola de reproduccion
class ColaReproduccionSheet extends StatelessWidget {
  const ColaReproduccionSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AudioProvider>(
      builder: (context, provider, _) {
        final queue = provider.queue;
        final currentIdx = provider.currentIndex;

        return DraggableScrollableSheet(
          initialChildSize: 0.6,
          minChildSize: 0.3,
          maxChildSize: 0.85,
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
                // Modo repeticion actual
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    _textoModoRepeticion(provider.repeatMode),
                    style: TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                ),
                const Divider(color: Colors.white12),
                // Lista
                Expanded(
                  child: queue.isEmpty
                      ? Center(
                          child: Text(
                            'La cola esta vacia',
                            style: TextStyle(color: Colors.white38),
                          ),
                        )
                      : ListView.builder(
                          controller: scrollController,
                          itemCount: queue.length,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemBuilder: (context, index) {
                            final track = queue[index];
                            final estaReproduciendo = index == currentIdx;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              decoration: BoxDecoration(
                                color: estaReproduciendo
                                    ? const Color(0xFF00C6FF).withOpacity(0.1)
                                    : Colors.white.withOpacity(0.03),
                                borderRadius: BorderRadius.circular(12),
                                border: estaReproduciendo
                                    ? Border.all(color: const Color(0xFF00C6FF).withOpacity(0.3))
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
                                title: Text(
                                  track.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.rajdhani(
                                    color: estaReproduciendo
                                        ? const Color(0xFF00C6FF)
                                        : Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                subtitle: Text(
                                  track.author,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: estaReproduciendo
                                        ? const Color(0xFF00C6FF).withOpacity(0.6)
                                        : Colors.white38,
                                    fontSize: 12,
                                  ),
                                ),
                                trailing: estaReproduciendo
                                    ? const Icon(Icons.equalizer, color: Color(0xFF00C6FF), size: 20)
                                    : IconButton(
                                        icon: const Icon(Icons.close, color: Colors.white24, size: 18),
                                        onPressed: () => provider.removeFromQueue(index),
                                      ),
                                onTap: () {
                                  if (!estaReproduciendo) {
                                    provider.playTrack(track);
                                  }
                                },
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  String _textoModoRepeticion(RepeatMode mode) {
    switch (mode) {
      case RepeatMode.off:
        return 'Repeticion: Desactivada';
      case RepeatMode.list:
        return 'Repeticion: Lista completa';
      case RepeatMode.single:
        return 'Repeticion: Cancion actual';
    }
  }
}
