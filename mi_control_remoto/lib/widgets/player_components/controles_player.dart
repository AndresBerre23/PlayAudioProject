import 'package:flutter/material.dart';
import '../../providers/audio_provider.dart';

class ControlesPlayer extends StatelessWidget {
  final bool isPlaying;
  final RepeatMode repeatMode;
  final VoidCallback onPlayPause;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onRepeat;
  final Function(String, {IconData? icono}) onMostrarFeedback;

  const ControlesPlayer({
    super.key,
    required this.isPlaying,
    required this.repeatMode,
    required this.onPlayPause,
    required this.onPrevious,
    required this.onNext,
    required this.onRepeat,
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
              repeatMode == RepeatMode.single ? Icons.repeat_one : Icons.repeat,
              color: repeatMode == RepeatMode.off ? Colors.white38 : const Color(0xFF00C6FF),
              size: 26,
            ),
            onPressed: () {
              onRepeat();
              String texto;
              IconData iconoFeedback;
              switch (repeatMode) {
                case RepeatMode.off:
                  texto = 'Repetir toda la cola';
                  iconoFeedback = Icons.repeat;
                  break;
                case RepeatMode.list:
                  texto = 'Repetir cancion actual';
                  iconoFeedback = Icons.repeat_one;
                  break;
                case RepeatMode.single:
                  texto = 'Repetir desactivado';
                  iconoFeedback = Icons.repeat;
                  break;
              }
              onMostrarFeedback(texto, icono: iconoFeedback);
            },
          ),
          IconButton(
            icon: const Icon(Icons.skip_previous_rounded, color: Colors.white, size: 40),
            onPressed: () {
              onPrevious();
              onMostrarFeedback('Cancion anterior', icono: Icons.skip_previous_rounded);
            },
          ),
          GestureDetector(
            onTap: () {
              onPlayPause();
              onMostrarFeedback(
                isPlaying ? 'Pausado' : 'Reproduciendo',
                icono: isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              );
            },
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
          IconButton(
            icon: const Icon(Icons.skip_next_rounded, color: Colors.white, size: 40),
            onPressed: () {
              onNext();
              onMostrarFeedback('Siguiente cancion', icono: Icons.skip_next_rounded);
            },
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }
}
