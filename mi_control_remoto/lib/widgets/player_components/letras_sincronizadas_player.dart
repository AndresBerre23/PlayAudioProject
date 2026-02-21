import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../providers/audio_provider.dart';
import '../equalizer_loading.dart';

class LetrasSincronizadas extends StatefulWidget {
  final AudioProvider provider;
  final double current;
  final ScrollController scrollController;

  const LetrasSincronizadas({
    super.key,
    required this.provider,
    required this.current,
    required this.scrollController,
  });

  @override
  State<LetrasSincronizadas> createState() => _LetrasSincronizadasState();
}

class _LetrasSincronizadasState extends State<LetrasSincronizadas> {
  bool _isVisible = true;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted) {
        setState(() => _isVisible = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = widget.provider;
    final current = widget.current;

    final lyrics = provider.currentLyrics;
    final bool hayLetras = lyrics != null && lyrics.isNotEmpty;

    int activeIndex = 0;
    if (hayLetras) {
      for (int i = 0; i < lyrics.length; i++) {
        if (lyrics[i].time.inMilliseconds / 1000 <= current + 0.5) {
          activeIndex = i;
        } else {
          break;
        }
      }
      if (widget.scrollController.hasClients) {
        final offset = activeIndex * 60.0;
        widget.scrollController.animateTo(
          offset,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
      }
    }

    return Stack(
      children: [
        // Contenido de letras o mensaje de carga
        if (provider.isLoadingLyrics)
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const EqualizerLoading(
                  width: 80,
                  height: 50,
                ),
                const SizedBox(height: 20),
                Text(
                  'Buscando letra...',
                  style: GoogleFonts.rajdhani(
                    color: Colors.white70,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          )
        else if (hayLetras)
          ShaderMask(
            shaderCallback: (Rect bounds) {
              return const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.white, Colors.white, Colors.transparent],
                stops: [0.0, 0.2, 0.8, 1.0],
              ).createShader(bounds);
            },
            child: ListView.builder(
              controller: widget.scrollController,
              physics: const BouncingScrollPhysics(),
              itemCount: lyrics.length,
              padding: EdgeInsets.symmetric(
                vertical: MediaQuery.of(context).size.height * 0.35,
                horizontal: 20,
              ),
              itemBuilder: (context, index) {
                final isCurrent = index == activeIndex;
                return Container(
                  height: 60,
                  alignment: Alignment.center,
                  child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 300),
                    style: GoogleFonts.rajdhani(
                      color: isCurrent ? const Color(0xFF00C6FF) : Colors.white54,
                      fontSize: isCurrent ? 26 : 18,
                      fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
                      shadows: [
                        const Shadow(color: Colors.black, blurRadius: 4, offset: Offset(1, 1)),
                        const Shadow(color: Colors.black, blurRadius: 12, offset: Offset(-1, -1)),
                        const Shadow(color: Colors.black, blurRadius: 20, offset: Offset(0, 0)),
                      ],
                    ),
                    child: Text(
                      lyrics[index].text,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                );
              },
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(bottom: 100),
            child: Center(
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 800),
                opacity: _isVisible ? 1.0 : 0.0,
                child: Text(
                  'Letras no disponibles',
                  style: GoogleFonts.rajdhani(
                    color: Colors.white,
                    fontSize: 20,
                    shadows: [
                      const Shadow(color: Colors.black, blurRadius: 4, offset: Offset(2, 2)),
                      const Shadow(color: Colors.black, blurRadius: 10, offset: Offset(-1, -1)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        // Botones siempre visibles
        Positioned(
          bottom: 30,
          left: 0,
          right: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: GestureDetector(
                  onTap: () => provider.previousTrack(),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.black.withOpacity(0.3),
                      border: Border.all(color: Colors.white.withOpacity(0.1)),
                    ),
                    child: Icon(
                      Icons.skip_previous_rounded,
                      color: Colors.white.withOpacity(0.5),
                      size: 24,
                    ),
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => provider.togglePlayPause(),
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.black.withOpacity(0.3),
                    border: Border.all(color: const Color(0xFF00C6FF).withOpacity(0.2)),
                  ),
                  child: Icon(
                    provider.isPlayingMusic ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: Colors.white.withOpacity(0.6),
                    size: 30,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: GestureDetector(
                  onTap: () => provider.nextTrack(),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.black.withOpacity(0.3),
                      border: Border.all(color: Colors.white.withOpacity(0.1)),
                    ),
                    child: Icon(
                      Icons.skip_next_rounded,
                      color: Colors.white.withOpacity(0.5),
                      size: 24,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
