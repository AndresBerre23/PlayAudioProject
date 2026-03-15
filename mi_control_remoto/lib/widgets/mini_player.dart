import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/audio_provider.dart';
import '../screens/player_screen.dart';
import '../screens/player_screen_remote.dart';

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AudioProvider>(builder: (_, provider, __) {
      final track = provider.currentTrack ?? provider.lastTrack;
      if (track == null) return const SizedBox.shrink();

      final isPlaying = provider.isPlayingMusic;
      
      return GestureDetector(
        onTap: () {
          if (provider.currentTrack != null) {
            Navigator.push(
              context,
              PageRouteBuilder(
                pageBuilder: (context, animation, secondaryAnimation) => 
                    provider.isLocalMode ? const PlayerScreen() : const PlayerScreenRemote(),
                transitionsBuilder: (context, animation, secondaryAnimation, child) {
                  const begin = Offset(0.0, 1.0);
                  const end = Offset.zero;
                  const curve = Curves.easeInOut;
                  var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
                  return SlideTransition(
                    position: animation.drive(tween),
                    child: child,
                  );
                },
                transitionDuration: const Duration(milliseconds: 350),
              ),
            );
          } else if (provider.lastTrack != null) {
            provider.playTrack(provider.lastTrack!);
            Navigator.push(
              context,
              PageRouteBuilder(
                pageBuilder: (context, animation, secondaryAnimation) => 
                    provider.isLocalMode ? const PlayerScreen() : const PlayerScreenRemote(),
                transitionsBuilder: (context, animation, secondaryAnimation, child) {
                  const begin = Offset(0.0, 1.0);
                  const end = Offset.zero;
                  const curve = Curves.easeInOut;
                  var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
                  return SlideTransition(
                    position: animation.drive(tween),
                    child: child,
                  );
                },
                transitionDuration: const Duration(milliseconds: 350),
              ),
            );
          }
        },
        child: Container(
          color: const Color(0xFF1A1A2E), // mismo color oscuro de la app
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              // Imagen de la carátula
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Image.network(
                  track.thumbnailUrl,
                  width: 48,
                  height: 48,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    width: 48,
                    height: 48,
                    color: Colors.black26,
                    child: const Icon(Icons.music_note, color: Colors.white54),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Título y artista
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      track.title,
                      style: const TextStyle(
                          color: Colors.white, 
                          fontSize: 14, 
                          fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      track.author,
                      style: TextStyle(
                          color: Colors.white.withOpacity(0.7), 
                          fontSize: 12),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              // Botón reproducir / pausa
              IconButton(
                icon: Icon(
                  isPlaying && provider.currentTrack != null 
                    ? Icons.pause 
                    : Icons.play_arrow,
                  color: const Color(0xFF00C6FF),
                  size: 32,
                ),
                onPressed: () {
                  if (provider.currentTrack == null && provider.lastTrack != null) {
                    provider.playTrack(provider.lastTrack!);
                  } else {
                    provider.togglePlayPause();
                  }
                },
              ),
            ],
          ),
        ),
      );
    });
  }
}
