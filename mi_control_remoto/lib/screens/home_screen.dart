import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:ui';
import '../providers/audio_provider.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _ipController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = Provider.of<AudioProvider>(context, listen: false);
      _ipController.text = provider.ip;
    });
  }

  @override
  Widget build(BuildContext context) {
    final audioProvider = Provider.of<AudioProvider>(context);

    return Scaffold(
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(), // Cerrar teclado al tocar fuera
        child: Stack(
          children: [
            // Fondo Gamer
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF0F2027), Color(0xFF203A43), Color(0xFF2C5364)],
                ),
              ),
            ),
            
            // Contenido
            SafeArea(
              child: Column(
                children: [
                  // App Bar Custom
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                    child: Center(
                      child: Text(
                        'RÜX CONTROL',
                        style: GoogleFonts.orbitron(
                          textStyle: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 2,
                            shadows: [Shadow(color: Colors.blueAccent, blurRadius: 10)],
                          ),
                        ),
                      ),
                    ),
                  ),

                  Spacer(),

                  // Contenido Principal: Input IP ó Controles
                  if (!audioProvider.isConnected)
                    _buildConnectionPanel(context, audioProvider)
                  else
                    _buildControlsPanel(context, audioProvider),

                  Spacer(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConnectionPanel(BuildContext context, AudioProvider provider) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 30),
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.5),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white24),
        boxShadow: [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 20,
            spreadRadius: 5,
          )
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.wifi_off, color: Colors.white54, size: 50),
          const SizedBox(height: 20),
          Text(
            'Desconectado',
            style: GoogleFonts.orbitron(
              color: Colors.white,
              fontSize: 20,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Ingresa la IP de tu PC para conectar',
            style: TextStyle(color: Colors.grey),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _ipController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(color: Colors.white, fontSize: 18),
            textAlign: TextAlign.center,
            decoration: InputDecoration(
              hintText: 'Ej: 192.168.1.15',
              hintStyle: TextStyle(color: Colors.grey[700]),
              filled: true,
              fillColor: Colors.white.withOpacity(0.1),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(vertical: 15, horizontal: 20),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                provider.saveSettings(_ipController.text);
                FocusScope.of(context).unfocus();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.cyanAccent,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
                elevation: 10,
                shadowColor: Colors.cyanAccent.withOpacity(0.5),
              ),
              child: const Text('CONECTAR', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlsPanel(BuildContext context, AudioProvider provider) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Indicador Circular
        Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.black.withOpacity(0.3),
                boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 20, spreadRadius: 5)],
              ),
            ),
            SizedBox(
              width: 220,
              height: 220,
              child: CircularProgressIndicator(
                value: provider.volume / 100,
                strokeWidth: 15,
                valueColor: AlwaysStoppedAnimation<Color>(
                    provider.isMuted ? Colors.redAccent : Colors.cyanAccent),
                backgroundColor: Colors.white10,
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${provider.volume.toInt()}%',
                  style: GoogleFonts.orbitron(
                    textStyle: const TextStyle(
                      color: Colors.white,
                      fontSize: 50,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  provider.isMuted ? 'MUTED' : 'ONLINE',
                  style: TextStyle(
                    color: provider.isMuted ? Colors.redAccent : Colors.greenAccent,
                    fontSize: 12,
                    letterSpacing: 1.5,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 50),

        // Slider
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: provider.isMuted ? Colors.redAccent : Colors.cyanAccent,
              inactiveTrackColor: Colors.white10,
              trackHeight: 4.0,
              thumbColor: Colors.white,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10.0),
              overlayColor: (provider.isMuted ? Colors.redAccent : Colors.cyanAccent).withOpacity(0.2),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 20.0),
            ),
            child: Slider(
              value: provider.volume,
              min: 0,
              max: 100,
              onChanged: (value) {
                provider.setVolume(value);
              },
            ),
          ),
        ),

        const SizedBox(height: 30),

        // Botón Mute
        GestureDetector(
          onTap: () => provider.toggleMute(),
          child: Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: provider.isMuted ? Colors.redAccent.withOpacity(0.2) : Colors.white.withOpacity(0.1),
              shape: BoxShape.circle,
              border: Border.all(
                color: provider.isMuted ? Colors.redAccent : Colors.white24,
                width: 2,
              ),
            ),
            child: Icon(
              provider.isMuted ? Icons.volume_off : Icons.volume_up,
              color: Colors.white,
              size: 30,
            ),
          ),
        ),
      ],
    );
  }
}
