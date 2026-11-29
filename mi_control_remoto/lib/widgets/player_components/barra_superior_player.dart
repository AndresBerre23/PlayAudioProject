import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class BarraSuperiorPlayer extends StatelessWidget {
  final bool mostrarLetra;
  final bool videoFondoActivo;
  final VoidCallback onToggleLetra;
  final VoidCallback onToggleVideoFondo;
  final VoidCallback onVolver;
  final VoidCallback onAbrirAjustes;
  final Function(String, {IconData? icono}) onMostrarFeedback;

  /// Botón opcional para pasar la música a la PC o al teléfono (FEAT-01).
  final IconData? iconoTransferir;
  final VoidCallback? onTransferir;

  const BarraSuperiorPlayer({
    super.key,
    required this.mostrarLetra,
    required this.videoFondoActivo,
    required this.onToggleLetra,
    required this.onToggleVideoFondo,
    required this.onVolver,
    required this.onAbrirAjustes,
    required this.onMostrarFeedback,
    this.iconoTransferir,
    this.onTransferir,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white, size: 32),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: onVolver,
          ),
          Text(
            'REPRODUCIENDO',
            style: GoogleFonts.rajdhani(
              color: Colors.white54,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (onTransferir != null) ...[
                GestureDetector(
                  onTap: onTransferir,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: const BoxDecoration(shape: BoxShape.circle),
                    child: Icon(iconoTransferir ?? Icons.swap_horiz, color: const Color(0xFF00C6FF), size: 22),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              GestureDetector(
                onTap: onToggleLetra,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: mostrarLetra ? const Color(0xFF00C6FF).withOpacity(0.2) : Colors.transparent,
                  ),
                  child: Icon(
                    Icons.lyrics,
                    color: mostrarLetra ? const Color(0xFF00C6FF) : Colors.white54,
                    size: 22,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () {
                  onToggleVideoFondo();
                  onMostrarFeedback(
                    videoFondoActivo ? 'Fondo animado OFF' : 'Fondo animado ON',
                    icono: Icons.wallpaper,
                  );
                },
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: videoFondoActivo ? const Color(0xFF00C6FF).withOpacity(0.2) : Colors.transparent,
                  ),
                  child: Icon(
                    Icons.wallpaper,
                    color: videoFondoActivo ? const Color(0xFF00C6FF) : Colors.white54,
                    size: 22,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: onAbrirAjustes,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.transparent,
                  ),
                  child: const Icon(
                    Icons.settings,
                    color: Colors.white54,
                    size: 22,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
