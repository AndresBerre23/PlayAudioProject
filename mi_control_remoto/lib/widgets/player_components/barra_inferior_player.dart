import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../providers/audio_provider.dart';

class BarraInferiorPlayer extends StatelessWidget {
  final bool autoplaySugeridas;
  final VoidCallback onToggleAutoplay;
  final VoidCallback onMostrarVolumen;
  final VoidCallback onMostrarCola;
  final Function(String, {IconData? icono}) onMostrarFeedback;

  const BarraInferiorPlayer({
    super.key,
    required this.autoplaySugeridas,
    required this.onToggleAutoplay,
    required this.onMostrarVolumen,
    required this.onMostrarCola,
    required this.onMostrarFeedback,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 30),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          IconButton(
            icon: Icon(
              Icons.auto_awesome,
              color: autoplaySugeridas ? const Color(0xFFFF6B9D) : Colors.white24,
              size: 22,
            ),
            tooltip: 'Autoplay sugeridas',
            onPressed: () {
              onToggleAutoplay();
              onMostrarFeedback(
                autoplaySugeridas ? 'Autoplay desactivado' : 'Autoplay activado',
                icono: Icons.auto_awesome,
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.volume_up, color: Colors.white54, size: 24),
            tooltip: 'Volumen',
            onPressed: onMostrarVolumen,
          ),
          IconButton(
            icon: const Icon(Icons.queue_music, color: Colors.white54, size: 24),
            tooltip: 'Cola de reproduccion',
            onPressed: onMostrarCola,
          ),
        ],
      ),
    );
  }
}

class ModalVolumen extends StatelessWidget {
  final AudioProvider provider;

  const ModalVolumen({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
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
              Row(
                children: [
                  const Icon(Icons.desktop_windows, color: Color(0xFF00FF88), size: 20),
                  const SizedBox(width: 8),
                  Text('Sistema PC/Telefono', style: GoogleFonts.rajdhani(color: Colors.white)),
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
  }
}
