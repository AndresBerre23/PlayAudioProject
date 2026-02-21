import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/audio_provider.dart';
import '../widgets/cola_reproduccion_sheet.dart';

// Pantalla de reproductor estilo app de musica
class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  bool _videoFondoActivo = false;
  bool _mostrarLetra = false;
  bool _isVideoReady = false;
  YoutubePlayerController? _ytController;
  final ScrollController _letrasScrollController = ScrollController();
  
  String? _videoIdActual;

  @override
  void initState() {
    super.initState();
    _cargarPreferenciaVideoFondo();
    // Solicitar estado actual al PC al abrir
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = Provider.of<AudioProvider>(context, listen: false);
      provider.solicitarEstadoActual();
    });
  }

  // Cargar preferencia guardada
  Future<void> _cargarPreferenciaVideoFondo() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _videoFondoActivo = prefs.getBool('videoFondoActivo') ?? false;
    });
  }

  // Guardar preferencia
  Future<void> _guardarPreferenciaVideoFondo(bool valor) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('videoFondoActivo', valor);
  }

  // Cargar video en YoutubePlayer
  void _cargarVideoFondo(String videoId) {
    if (_videoIdActual == videoId) return;
    _videoIdActual = videoId;
    
    setState(() {
      _isVideoReady = false;
    });

    final crearControlador = () {
      _ytController = YoutubePlayerController(
        initialVideoId: videoId,
        flags: const YoutubePlayerFlags(
          autoPlay: true,
          mute: true,
          disableDragSeek: true,
          loop: true,
          isLive: false,
          forceHD: true,
          enableCaption: false,
          hideControls: true,
          hideThumbnail: true,
        ),
      );
      // Forzar mute en cuanto esté listo para solventar bug del flag mute en iOS/Android
      _ytController!.addListener(() {
         if (_ytController!.value.isReady) {
            _ytController!.mute();
            _ytController!.setVolume(0);
         }
         // Mostramos el video recien cuando arranca a reproducirse para evitar el circulo de carga nativo
         if (_ytController!.value.playerState == PlayerState.playing && !_isVideoReady) {
            setState(() {
              _isVideoReady = true;
            });
         }
      });
      setState(() {});
    };
    
    if (_ytController != null) {
      // Destruimos por completo siempre el controlador viejo ya que reusarlo o inyectar .load en background causa retención visual del video anterior en el layer subyacente de Flutter
      final viejoControlador = _ytController;
      _ytController = null;
      setState(() {}); // Forzar desmonte
      Future.delayed(const Duration(milliseconds: 100), () {
        viejoControlador?.dispose();
        crearControlador();
      });
    } else {
      crearControlador();
    }
  }

  @override
  void dispose() {
    _ytController?.dispose();
    _letrasScrollController.dispose();
    super.dispose();
  }

  // Mostrar SnackBar con feedback
  void _mostrarFeedback(String mensaje, {IconData? icono}) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icono != null) ...[
              Icon(icono, color: const Color(0xFF00C6FF), size: 18),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                mensaje,
                style: GoogleFonts.rajdhani(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF1A1A2E),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 2),
        margin: const EdgeInsets.symmetric(horizontal: 40, vertical: 10),
      ),
    );
  }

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
        final valoracion = provider.valoracionActual;

        // Extraemos videoId (ya sea del track actual o parcheando el thumbnail si viene de PC)
        final String currentVideoId = provider.currentTrack?.videoId ?? 
            (thumbnail.isNotEmpty ? RegExp(r'vi/([^/]+)/').firstMatch(thumbnail)?.group(1) ?? '' : '');

        // Si el video de fondo está activo y la canción cambió, cargamos el nuevo video
        if (_videoFondoActivo && currentVideoId.isNotEmpty && _videoIdActual != currentVideoId) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _cargarVideoFondo(currentVideoId);
          });
        }

        return Scaffold(
          backgroundColor: Colors.transparent, // Hacer transparente para ver el video detrás
          body: Stack(
            children: [
              // Fondo con video real (YoutubePlayer) o thumbnail segun toggle
              if (_videoFondoActivo && currentVideoId.isNotEmpty && _ytController != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Transform.scale(
                      scale: 1.8, // Escalonamiento suave solo para recortar letterbox
                      child: FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(
                          // Simulamos un reproductor de TV (alto completo del dispositivo, ancho 16:9 relacional)
                          // Esto fuerza a que YouTube sirva al menos 720p/1080p nativo
                          height: MediaQuery.of(context).size.height,
                          width: MediaQuery.of(context).size.height * (16 / 9),
                           child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 500),
                            opacity: _isVideoReady ? 1.0 : 0.0,
                            child: YoutubePlayer(
                              key: ValueKey('yt_player_$currentVideoId'),
                              controller: _ytController!,
                              showVideoProgressIndicator: false,
                              progressIndicatorColor: Colors.transparent,
                              bufferIndicator: const SizedBox(), // Quita el circulo de carga
                              onReady: () {
                                _ytController!.setVolume(0); // Silenciar
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              // Desenfoque sobre el video en vista normal
              if (_videoFondoActivo && currentVideoId.isNotEmpty && _ytController != null)
                Positioned.fill(
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 300),
                    opacity: !_mostrarLetra ? 1.0 : 0.0,
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5), // Blur base
                      child: Container(
                        color: const Color(0xFF0F0F1A).withOpacity(0.4), // Overlay más oscuro
                      ),
                    ),
                  ),
                ),
              // Fondo con thumbnail (solo si video fondo desactivado)
              if (!_videoFondoActivo && thumbnail.isNotEmpty)
                Positioned.fill(
                  child: Opacity(
                    opacity: 0.15,
                    child: Image.network(
                      thumbnail,
                      key: ValueKey(thumbnail),
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox(),
                    ),
                  ),
                ),
              // Gradiente sobre el fondo (oculto en modo letra para que el video brille)
              Positioned.fill(
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 300),
                  opacity: !_mostrarLetra ? 1.0 : 0.0,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: _videoFondoActivo
                            ? [
                                const Color(0xFF0F0F1A).withOpacity(0.2), // Techo semi-transparente
                                const Color(0xFF0F0F1A).withOpacity(0.6), // Centro oscurecido
                                const Color(0xFF0F0F1A), // Base sólida
                              ]
                            : [
                                Colors.transparent,
                                const Color(0xFF0F0F1A),
                                const Color(0xFF0F0F1A),
                              ],
                        stops: const [0.0, 0.4, 1.0],
                      ),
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
                    
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        transitionBuilder: (Widget child, Animation<double> animation) {
                          return FadeTransition(opacity: animation, child: child);
                        },
                        child: _mostrarLetra
                            ? _buildLetrasSincronizadas(provider, current)
                            : Column(
                                key: const ValueKey('PlayerControls'),
                                children: [
                                  const Spacer(flex: 1),
                                  // Portada
                                  _buildPortada(thumbnail),
                                  const SizedBox(height: 20),
                                  // Botones like/dislike
                                  _buildBotonesValoracion(provider, valoracion),
                                  const SizedBox(height: 10),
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
                    ),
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
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Centro absoluto
          Text(
            'REPRODUCIENDO',
            style: GoogleFonts.rajdhani(
              color: Colors.white54,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
            ),
          ),
          // Botones a los lados
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Izquierda: Volver
              IconButton(
                icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white, size: 32),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () => Navigator.pop(context),
              ),
              // Derecha: Acciones
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Toggle Letra
                  GestureDetector(
                    onTap: () {
                      setState(() => _mostrarLetra = !_mostrarLetra);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _mostrarLetra ? const Color(0xFF00C6FF).withOpacity(0.2) : Colors.transparent,
                      ),
                      child: Icon(
                        Icons.lyrics,
                        color: _mostrarLetra ? const Color(0xFF00C6FF) : Colors.white54,
                        size: 22,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Toggle video fondo
                  GestureDetector(
                    onTap: () {
                      setState(() => _videoFondoActivo = !_videoFondoActivo);
                      _guardarPreferenciaVideoFondo(_videoFondoActivo);
                      if (_videoFondoActivo) {
                        String videoId = provider.currentTrack?.videoId ?? '';
                        if (videoId.isEmpty && provider.currentVideoThumbnail.isNotEmpty) {
                          videoId = RegExp(r'vi/([^/]+)/').firstMatch(provider.currentVideoThumbnail)?.group(1) ?? '';
                        }
                        if (videoId.isNotEmpty) _cargarVideoFondo(videoId);
                      } else {
                        // Detenemos el video si se apaga para ahorrar recursos
                        _ytController?.pause();
                      }
                      _mostrarFeedback(
                        _videoFondoActivo ? 'Fondo animado ON' : 'Fondo animado OFF',
                        icono: Icons.wallpaper,
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _videoFondoActivo
                            ? const Color(0xFF00C6FF).withOpacity(0.2)
                            : Colors.transparent,
                      ),
                      child: Icon(
                        Icons.wallpaper,
                        color: _videoFondoActivo
                            ? const Color(0xFF00C6FF)
                            : Colors.white54,
                        size: 22,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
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
                key: ValueKey(thumbnail),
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

  // Botones de like y dislike
  Widget _buildBotonesValoracion(AudioProvider provider, String valoracion) {
    final isLoggedIn = provider.isLoggedIn;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Dislike
        _botonValoracion(
          icono: valoracion == 'dislike'
              ? Icons.thumb_down_alt
              : Icons.thumb_down_alt_outlined,
          color: valoracion == 'dislike'
              ? const Color(0xFFFF6B6B)
              : Colors.white38,
          onPressed: () async {
            if (!isLoggedIn) {
              _mostrarFeedback(
                'Inicia sesion para valorar',
                icono: Icons.login,
              );
              return;
            }
            final ok = await provider.darDislikeActual();
            if (ok) {
              final nuevoEstado = provider.valoracionActual;
              _mostrarFeedback(
                nuevoEstado == 'dislike'
                    ? 'No me gusta marcado'
                    : 'Valoracion eliminada',
                icono: nuevoEstado == 'dislike'
                    ? Icons.thumb_down_alt
                    : Icons.remove_circle_outline,
              );
            }
          },
        ),
        const SizedBox(width: 30),
        // Like
        _botonValoracion(
          icono: valoracion == 'like'
              ? Icons.thumb_up_alt
              : Icons.thumb_up_alt_outlined,
          color: valoracion == 'like'
              ? const Color(0xFF00C6FF)
              : Colors.white38,
          onPressed: () async {
            if (!isLoggedIn) {
              _mostrarFeedback(
                'Inicia sesion para valorar',
                icono: Icons.login,
              );
              return;
            }
            final ok = await provider.darLikeActual();
            if (ok) {
              final nuevoEstado = provider.valoracionActual;
              _mostrarFeedback(
                nuevoEstado == 'like'
                    ? 'Me gusta marcado'
                    : 'Valoracion eliminada',
                icono: nuevoEstado == 'like'
                    ? Icons.thumb_up_alt
                    : Icons.remove_circle_outline,
              );
            }
          },
        ),
      ],
    );
  }

  Widget _botonValoracion({
    required IconData icono,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(icono, color: color, size: 26),
        ),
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

  // Controles principales: repetir, anterior, play/pause, siguiente, shuffle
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
            onPressed: () {
              provider.toggleRepeatMode();
              final modo = provider.repeatMode;
              String texto;
              IconData iconoFeedback;
              switch (modo) {
                case RepeatMode.off:
                  texto = 'Repetir desactivado';
                  iconoFeedback = Icons.repeat;
                  break;
                case RepeatMode.list:
                  texto = 'Repetir toda la cola';
                  iconoFeedback = Icons.repeat;
                  break;
                case RepeatMode.single:
                  texto = 'Repetir cancion actual';
                  iconoFeedback = Icons.repeat_one;
                  break;
              }
              _mostrarFeedback(texto, icono: iconoFeedback);
            },
          ),
          // Anterior
          IconButton(
            icon: const Icon(Icons.skip_previous_rounded, color: Colors.white, size: 40),
            onPressed: () {
              provider.previousTrack();
              _mostrarFeedback('Cancion anterior', icono: Icons.skip_previous_rounded);
            },
          ),
          // Play/Pause
          GestureDetector(
            onTap: () {
              provider.togglePlayPause();
              _mostrarFeedback(
                provider.isPlayingMusic ? 'Reproduciendo' : 'Pausado',
                icono: provider.isPlayingMusic
                    ? Icons.play_arrow_rounded
                    : Icons.pause_rounded,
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
          // Siguiente
          IconButton(
            icon: const Icon(Icons.skip_next_rounded, color: Colors.white, size: 40),
            onPressed: () {
              provider.nextTrack();
              _mostrarFeedback('Siguiente cancion', icono: Icons.skip_next_rounded);
            },
          ),
          // Placeholder para simetria
          const SizedBox(width: 48),
        ],
      ),
    );
  }

  // Barra inferior: autoplay + volumen + cola
  Widget _buildBarraInferior(BuildContext context, AudioProvider provider) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 30),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          // Autoplay sugeridas
          IconButton(
            icon: Icon(
              Icons.auto_awesome,
              color: provider.autoplaySugeridas
                  ? const Color(0xFFFF6B9D)
                  : Colors.white24,
              size: 22,
            ),
            tooltip: 'Autoplay sugeridas',
            onPressed: () {
              provider.toggleAutoplaySugeridas();
              _mostrarFeedback(
                provider.autoplaySugeridas
                    ? 'Autoplay activado'
                    : 'Autoplay desactivado',
                icono: Icons.auto_awesome,
              );
            },
          ),
          // Volumen
          IconButton(
            icon: const Icon(Icons.volume_up, color: Colors.white54, size: 24),
            tooltip: 'Volumen',
            onPressed: () => _mostrarVolumen(context, provider),
          ),
          // Cola de reproduccion
          IconButton(
            icon: const Icon(Icons.queue_music, color: Colors.white54, size: 24),
            tooltip: 'Cola de reproduccion',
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

  // Vista de Letras (Karaoke)
  Widget _buildLetrasSincronizadas(AudioProvider provider, double current) {
    if (provider.isLoadingLyrics) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFF00C6FF)));
    }
    
    final lyrics = provider.currentLyrics;
    final bool hayLetras = lyrics != null && lyrics.isNotEmpty;

    // Calcular indice activo
    int activeIndex = 0;
    if (hayLetras) {
      for (int i = 0; i < lyrics.length; i++) {
        if (lyrics[i].time.inMilliseconds / 1000 <= current + 0.5) {
          activeIndex = i;
        } else {
          break;
        }
      }
      // Scroll suave a la posicion activa
      if (_letrasScrollController.hasClients) {
        final offset = activeIndex * 60.0;
        _letrasScrollController.animateTo(
          offset,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
      }
    }

    return Stack(
      children: [
        // Contenido de letras o aviso
        if (hayLetras)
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
              controller: _letrasScrollController,
              physics: const BouncingScrollPhysics(),
              itemCount: lyrics!.length,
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
          const Center(child: _AvisoLetrasNoDisponibles()),

        // Controles sutiles superpuestos
        Positioned(
          bottom: 30,
          left: 0,
          right: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Anterior (borde izquierdo)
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
              // Play/Pause (centro)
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
              // Siguiente (borde derecho)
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

// Widget auxiliar para mostrar y ocultar el aviso 5 segundos después de haberse montado
class _AvisoLetrasNoDisponibles extends StatefulWidget {
  const _AvisoLetrasNoDisponibles();

  @override
  State<_AvisoLetrasNoDisponibles> createState() => _AvisoLetrasNoDisponiblesState();
}

class _AvisoLetrasNoDisponiblesState extends State<_AvisoLetrasNoDisponibles> {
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
    return AnimatedOpacity(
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
    );
  }
}
