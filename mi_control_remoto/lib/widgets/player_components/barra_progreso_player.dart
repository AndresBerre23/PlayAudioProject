import 'package:flutter/material.dart';

class BarraProgresoPlayer extends StatelessWidget {
  final double current;
  final double total;
  final Function(double) onSeek;
  final String Function(double) formatearTiempo;

  const BarraProgresoPlayer({
    super.key,
    required this.current,
    required this.total,
    required this.onSeek,
    required this.formatearTiempo,
  });

  @override
  Widget build(BuildContext context) {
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
              onChanged: onSeek,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  formatearTiempo(safeCurrent),
                  style: const TextStyle(color: Colors.white38, fontSize: 12),
                ),
                Text(
                  formatearTiempo(safeTotal),
                  style: const TextStyle(color: Colors.white38, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
