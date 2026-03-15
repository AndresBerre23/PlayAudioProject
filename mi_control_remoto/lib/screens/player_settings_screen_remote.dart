import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/audio_provider.dart';

class PlayerSettingsScreenRemote extends StatelessWidget {
  const PlayerSettingsScreenRemote({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F1A),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Ajustes de PC',
          style: GoogleFonts.rajdhani(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: Consumer<AudioProvider>(
        builder: (context, provider, _) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSectionTitle('Opciones de Reproducción (PC)'),
                
                _buildSwitchOption(
                  'Cola Automática (Sugeridas)',
                  'Reproducir sugerencias al terminar la cola',
                  provider.autoplaySugeridas,
                  (value) => provider.toggleAutoplaySugeridas(),
                ),
                const Divider(color: Colors.white12, height: 30),

                _buildSwitchOption(
                  'Transición Suave (Mix)',
                  'Combina la actual con la siguiente sin pausas',
                  provider.mixMode,
                  (value) => provider.setMixMode(value),
                ),
                if (provider.mixMode) ...[
                  const SizedBox(height: 20),
                  _buildTransitionDurationSlider(context, provider),
                  const Divider(color: Colors.white12, height: 30),
                ],

                _buildSwitchOption(
                  'Omitir Silencios',
                  'Elimina los silencios automáticamente',
                  provider.skipSilence,
                  (value) => provider.setSkipSilence(value),
                ),
                
                const SizedBox(height: 40),
                Center(
                  child: Text(
                    'Estos ajustes se aplican directamente en la PC',
                    style: GoogleFonts.rajdhani(
                      color: Colors.white38,
                      fontSize: 14,
                      fontStyle: FontStyle.italic
                    ),
                  ),
                )
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Text(
        title,
        style: GoogleFonts.rajdhani(
          color: const Color(0xFFc864ff),
          fontSize: 18,
          fontWeight: FontWeight.bold,
          letterSpacing: 1,
        ),
      ),
    );
  }

  Widget _buildSwitchOption(String title, String subtitle, bool value, Function(bool) onChanged) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.rajdhani(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: GoogleFonts.rajdhani(
                    color: Colors.white38,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: const Color(0xFFc864ff),
            inactiveThumbColor: Colors.white24,
            inactiveTrackColor: Colors.white12,
          ),
        ],
      ),
    );
  }

  Widget _buildTransitionDurationSlider(BuildContext context, AudioProvider provider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Duración de Transición',
              style: GoogleFonts.rajdhani(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFc864ff).withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${provider.mixTransitionDuration}s',
                style: GoogleFonts.rajdhani(
                  color: const Color(0xFFc864ff),
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 4,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
            activeTrackColor: const Color(0xFFc864ff),
            inactiveTrackColor: Colors.white12,
            thumbColor: const Color(0xFFc864ff),
          ),
          child: Slider(
            value: provider.mixTransitionDuration.toDouble(),
            min: 3,
            max: 15,
            divisions: 12,
            onChanged: (value) => provider.setMixTransitionDuration(value.toInt()),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('3s', style: GoogleFonts.rajdhani(color: Colors.white38, fontSize: 12)),
            Text('15s', style: GoogleFonts.rajdhani(color: Colors.white38, fontSize: 12)),
          ],
        ),
      ],
    );
  }
}
