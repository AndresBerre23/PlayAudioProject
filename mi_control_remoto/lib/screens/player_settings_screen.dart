import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/audio_provider.dart';
import '../widgets/equalizer_loading.dart';
import '../widgets/aviso_bateria.dart';

class PlayerSettingsScreen extends StatefulWidget {
  const PlayerSettingsScreen({super.key});

  @override
  State<PlayerSettingsScreen> createState() => _PlayerSettingsScreenState();
}

class _PlayerSettingsScreenState extends State<PlayerSettingsScreen> {
  final List<String> _calidadOpciones = ['Baja', 'Media', 'Alta'];
  final List<String> _presetOpciones = ['Normal', 'Rock', 'Pop', 'Jazz', 'Clásica', 'Bass Boost', 'Electronic'];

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
          'Ajustes de Reproducción',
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
                _buildSectionTitle('Calidad de Audio'),
                _buildCalidadSelector(provider),
                const SizedBox(height: 30),
                _buildSectionTitle('Ecualizador'),
                _buildPresetSelector(provider),
                const SizedBox(height: 20),
                _buildEqualizerBands(provider),
                const SizedBox(height: 30),
                _buildSectionTitle('Opciones de Reproducción'),
                _buildSwitchOption(
                  'Omitir Silencios',
                  'Elimina los silencios automaticamente',
                  provider.skipSilence,
                  (value) => provider.setSkipSilence(value),
                ),
                const Divider(color: Colors.white12, height: 30),
                _buildSwitchOption(
                  'Modo Mix DJ',
                  'Transicion suave entre canciones',
                  provider.mixMode,
                  (value) => provider.setMixMode(value),
                ),
                if (provider.mixMode) ...[
                  const SizedBox(height: 20),
                  _buildTransitionDurationSlider(provider),
                ],
                const SizedBox(height: 30),
                _buildSectionTitle('Segundo plano'),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.battery_saver, color: Color(0xFF00C6FF)),
                  title: const Text('Que la música no se corte',
                      style: TextStyle(color: Colors.white)),
                  subtitle: const Text('Excluir PlayAudio del ahorro de batería',
                      style: TextStyle(color: Colors.white54)),
                  trailing: const Icon(Icons.chevron_right, color: Colors.white54),
                  onTap: () => mostrarAvisoBateria(context),
                ),
                const SizedBox(height: 40),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: GoogleFonts.rajdhani(
          color: const Color(0xFF00C6FF),
          fontSize: 18,
          fontWeight: FontWeight.bold,
          letterSpacing: 1,
        ),
      ),
    );
  }

  Widget _buildCalidadSelector(AudioProvider provider) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A2E),
        borderRadius: BorderRadius.circular(12),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: provider.audioQuality,
          isExpanded: true,
          dropdownColor: const Color(0xFF1A1A2E),
          icon: const Icon(Icons.arrow_drop_down, color: Color(0xFF00C6FF)),
          style: GoogleFonts.rajdhani(color: Colors.white, fontSize: 16),
          items: [
            DropdownMenuItem(value: 0, child: Text(_calidadOpciones[0])),
            DropdownMenuItem(value: 1, child: Text(_calidadOpciones[1])),
            DropdownMenuItem(value: 2, child: Text(_calidadOpciones[2])),
          ],
          onChanged: (value) {
            if (value != null) provider.setAudioQuality(value);
          },
        ),
      ),
    );
  }

  Widget _buildPresetSelector(AudioProvider provider) {
    return SizedBox(
      height: 40,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _presetOpciones.length,
        itemBuilder: (context, index) {
          final preset = _presetOpciones[index];
          final isSelected = provider.equalizerPreset == preset;
          return Padding(
            padding: const EdgeInsets.only(right: 10),
            child: GestureDetector(
              onTap: () => provider.setEqualizerPreset(preset),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFF00C6FF) : const Color(0xFF1A1A2E),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isSelected ? const Color(0xFF00C6FF) : Colors.white24,
                  ),
                ),
                child: Text(
                  preset,
                  style: GoogleFonts.rajdhani(
                    color: isSelected ? Colors.black : Colors.white70,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEqualizerBands(AudioProvider provider) {
    final bandas = ['60', '170', '310', '600', '1K', '3K', '6K', '12K', '14K', '16K'];
    
    return Container(
      height: 220,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A2E),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: List.generate(10, (index) {
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                height: 140,
                width: 28,
                child: RotatedBox(
                  quarterTurns: 3,
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 4,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                      overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                      activeTrackColor: const Color(0xFF00C6FF),
                      inactiveTrackColor: Colors.white12,
                      thumbColor: const Color(0xFF00C6FF),
                    ),
                    child: Slider(
                      value: provider.equalizerBands[index],
                      min: -10,
                      max: 10,
                      onChanged: (value) => provider.setEqualizerBand(index, value),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                bandas[index],
                style: GoogleFonts.rajdhani(
                  color: Colors.white54,
                  fontSize: 10,
                ),
              ),
            ],
          );
        }),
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
            activeColor: const Color(0xFF00C6FF),
            inactiveThumbColor: Colors.white24,
            inactiveTrackColor: Colors.white12,
          ),
        ],
      ),
    );
  }

  Widget _buildTransitionDurationSlider(AudioProvider provider) {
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
                color: const Color(0xFF00C6FF).withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${provider.mixTransitionDuration}s',
                style: GoogleFonts.rajdhani(
                  color: const Color(0xFF00C6FF),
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
            activeTrackColor: const Color(0xFF00C6FF),
            inactiveTrackColor: Colors.white12,
            thumbColor: const Color(0xFF00C6FF),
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
