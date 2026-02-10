import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/audio_provider.dart';
import '../widgets/cola_reproduccion_sheet.dart';

// Pantalla de reproductor estilo app de musica
class PlayerScreen extends StatelessWidget {
  const PlayerScreen({super.key});

  // Formatear segundos a mm:ss
  String _formatearTiempo(double seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds.toInt() % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AudioProvider>(
      builder: (context, provider, _) {
        final thumbnail = provider.currentVideoThumbnail;
        final title = provider.currentVideoTitle.isNotEmpty
            ? provider.currentVideoTitle
            : (provider.currentTrack?.title ?? 'Sin cancion');
        final author = provider.currentTrack?.author ?? '';
        final isPlaying = provider.isPlayingMusic;
        final current = provider.currentTime;
        final total = provider.totalDuration;
        final repeatMode = provider.repeatMode;

        return Scaffold(
          backgroundColor: const Color(0xFF0F0F1A),
          body: Stack(
            children: [
              // Fondo con thumbnail borroso
              if (thumbnail.isNotEmpty)
                Positioned.fill(
                  child: Opacity(
                    opacity: 0.15,
                    child: Image.network(
                      thumbnail,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox(),
                    ),
                  ),
                ),
              // Gradiente sobre el fondo
              Positioned.fill(
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Color(0xFF0F0F1A),
                        Color(0xFF0F0F1A),
                      ],
                      stops: [0.0, 0.4, 1.0],
                    ),
                  ),
                ),
              ),
              // Contenido principal
              SafeArea(
                child: Column(
                  children: [
                    // Barra superior
                    _buildBarraSuperior(context, provider),
                    const Spacer(flex: 1),
                    // Portada
                    _buildPortada(thumbnail),
                    const SizedBox(height: 30),
                    // Info de la cancion
                    _buildInfoCancion(title, author),
                    const SizedBox(height: 25),
                    // Barra de progreso
                    _buildBarraProgreso(context, provider, current, total),
                    const SizedBox(height: 20),
                    // Controles principales
                    _buildControles(provider, isPlaying, repeatMode),
                    const SizedBox(height: 20),
                    // Barra inferior (volumen + cola)
                    _buildBarraInferior(context, provider),
                    const Spacer(flex: 1),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // Barra superior con boton volver
  Widget _buildBarraSuperior(BuildContext context, AudioProvider provider) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white, size: 32),
            onPressed: () => Navigator.pop(context),
          ),
          const Spacer(),
          Text(
            'REPRODUCIENDO',
            style: GoogleFonts.rajdhani(
              color: Colors.white54,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
            ),
          ),
          const Spacer(),
          const SizedBox(width: 48),
        ],
      ),
    );
  }

  // Portada grande
  Widget _buildPortada(String thumbnail) {
    return Container(
      width: 280,
      height: 280,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00C6FF).withOpacity(0.2),
            blurRadius: 40,
            spreadRadius: 5,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: thumbnail.isNotEmpty
            ? Image.network(
                thumbnail,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _buildPlaceholderPortada(),
              )
            : _buildPlaceholderPortada(),
      ),
    );
  }

  Widget _buildPlaceholderPortada() {
    return Container(
      color: const Color(0xFF1A1A2E),
      child: const Center(
        child: Icon(Icons.music_note, color: Color(0xFF00C6FF), size: 80),
      ),
    );
  }

  // Titulo y artista
  Widget _buildInfoCancion(String title, String author) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 40),
      child: Column(
        children: [
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: GoogleFonts.rajdhani(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (author.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              author,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.rajdhani(
                color: Colors.white54,
                fontSize: 15,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Barra de progreso con tiempos
  Widget _buildBarraProgreso(
    BuildContext context, AudioProvider provider, double current, double total,
  ) {
    final safeTotal = total > 0 ? total : 1.0;
    final safeCurrent = current.clamp(0.0, safeTotal);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 30),
      child: Column(
        children: [
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
              activeTrackColor: const Color(0xFF00C6FF),
              inactiveTrackColor: Colors.white12,
              thumbColor: const Color(0xFF00C6FF),
              overlayColor: const Color(0xFF00C6FF).withOpacity(0.2),
            ),
            child: Slider(
              value: safeCurrent,
              min: 0,
              max: safeTotal,
              onChanged: (val) {
                provider.seekTo(val);
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _formatearTiempo(safeCurrent),
                  style: const TextStyle(color: Colors.white38, fontSize: 12),
                ),
                Text(
                  _formatearTiempo(safeTotal),
                  style: const TextStyle(color: Colors.white38, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Controles principales: repetir, anterior, play/pause, siguiente
  Widget _buildControles(AudioProvider provider, bool isPlaying, RepeatMode repeatMode) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 30),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          // Repetir
          IconButton(
            icon: Icon(
              repeatMode == RepeatMode.single
                  ? Icons.repeat_one
                  : Icons.repeat,
              color: repeatMode == RepeatMode.off
                  ? Colors.white38
                  : const Color(0xFF00C6FF),
              size: 26,
            ),
            onPressed: () => provider.toggleRepeatMode(),
          ),
          // Anterior
          IconButton(
            icon: const Icon(Icons.skip_previous_rounded, color: Colors.white, size: 40),
            onPressed: () => provider.previousTrack(),
          ),
          // Play/Pause
          GestureDetector(
            onTap: () => provider.togglePlayPause(),
            child: Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [Color(0xFF00C6FF), Color(0xFF0072FF)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF00C6FF).withOpacity(0.4),
                    blurRadius: 20,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Icon(
                isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                color: Colors.white,
                size: 40,
              ),
            ),
          ),
          // Siguiente
          IconButton(
            icon: const Icon(Icons.skip_next_rounded, color: Colors.white, size: 40),
            onPressed: () => provider.nextTrack(),
          ),
          // Placeholder para simetria
          const SizedBox(width: 48),
        ],
      ),
    );
  }

  // Barra inferior: volumen y cola
  Widget _buildBarraInferior(BuildContext context, AudioProvider provider) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 40),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          // Volumen
          IconButton(
            icon: const Icon(Icons.volume_up, color: Colors.white54, size: 24),
            onPressed: () => _mostrarVolumen(context, provider),
          ),
          // Cola de reproduccion
          IconButton(
            icon: const Icon(Icons.queue_music, color: Colors.white54, size: 24),
            onPressed: () => _mostrarCola(context),
          ),
        ],
      ),
    );
  }

  // Modal de volumen
  void _mostrarVolumen(BuildContext context, AudioProvider provider) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) {
        return Consumer<AudioProvider>(
          builder: (context, p, _) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40, height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text('Control de Volumen',
                    style: GoogleFonts.rajdhani(
                      color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 20),
                  // Volumen General
                  Row(
                    children: [
                      const Icon(Icons.desktop_windows, color: Color(0xFF00FF88), size: 20),
                      const SizedBox(width: 8),
                      Text('Sistema PC', style: GoogleFonts.rajdhani(color: Colors.white)),
                      const Spacer(),
                      Text('${p.volume.toInt()}%', style: const TextStyle(color: Color(0xFF00FF88))),
                    ],
                  ),
                  Slider(
                    value: p.volume, min: 0, max: 100,
                    activeColor: const Color(0xFF00FF88),
                    inactiveColor: Colors.white12,
                    onChanged: (val) => p.setVolume(val),
                  ),
                  const SizedBox(height: 10),
                  // Volumen YouTube
                  Row(
                    children: [
                      const Icon(Icons.music_note, color: Color(0xFF00C6FF), size: 20),
                      const SizedBox(width: 8),
                      Text('YouTube', style: GoogleFonts.rajdhani(color: Colors.white)),
                      const Spacer(),
                      Text('${p.musicVolume.toInt()}%', style: const TextStyle(color: Color(0xFF00C6FF))),
                    ],
                  ),
                  Slider(
                    value: p.musicVolume, min: 0, max: 100,
                    activeColor: const Color(0xFF00C6FF),
                    inactiveColor: Colors.white12,
                    onChanged: (val) => p.setMusicVolume(val),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // Modal de cola
  void _mostrarCola(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A2E),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const ColaReproduccionSheet(),
    );
  }
}
