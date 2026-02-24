import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:miniplayer/miniplayer.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/audio_provider.dart';
import '../screens/player_settings_screen.dart';
import '../widgets/cola_reproduccion_sheet.dart';
import '../widgets/player_components/barra_superior_player.dart';
import '../widgets/player_components/portada_player.dart';
import '../widgets/player_components/botones_valoracion.dart';
import '../widgets/player_components/info_cancion_player.dart';
import '../widgets/player_components/barra_progreso_player.dart';
import '../widgets/player_components/controles_player.dart';
import '../widgets/player_components/barra_inferior_player.dart';
import '../widgets/player_components/letras_sincronizadas_player.dart';
import '../main.dart';

class GlobalPlayer extends StatefulWidget {
  const GlobalPlayer({super.key});

  @override
  State<GlobalPlayer> createState() => _GlobalPlayerState();
}

class _GlobalPlayerState extends State<GlobalPlayer> {
  // controladores
  YoutubePlayerController? _ytController;
  final ValueNotifier<double> _expandProgress = ValueNotifier(0);
  final MiniplayerController _miniplayerController = MiniplayerController();
  final ScrollController _letrasScrollController = ScrollController();
  
  // estados
  bool _videoFondoActivo = false;
  bool _mostrarLetra = false;
  bool _isVideoReady = false;
  String? _videoIdActual;

  @override
  void initState() {
    super.initState();
    _cargarPreferenciaVideoFondo();
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = Provider.of<AudioProvider>(context, listen: false);
      provider.setExpandPlayerCallback(_expandToFull);
    });
  }

  // expandir reproductor con retardo preventivo
  void _expandToFull() {
    Future.delayed(const Duration(milliseconds: 150), () {
      if (mounted) {
        _miniplayerController.animateToHeight(state: PanelState.MAX);
      }
    });
  }

  Future<void> _cargarPreferenciaVideoFondo() async {
    final prefs = await SharedPreferences.getInstance();
    final audioProvider = Provider.of<AudioProvider>(context, listen: false);
    
    final savedPreference = prefs.getBool('videoFondoActivo');
    if (savedPreference != null) {
      _videoFondoActivo = savedPreference;
    } else {
      _videoFondoActivo = audioProvider.isLocalMode;
    }
    if (mounted) setState(() {});
  }

  Future<void> _guardarPreferenciaVideoFondo(bool valor) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('videoFondoActivo', valor);
  }

  void _cargarVideoFondo(String videoId) {
    if (_videoIdActual == videoId) return;
    _videoIdActual = videoId;
    
    final audioProvider = Provider.of<AudioProvider>(context, listen: false);
    
    setState(() {
      _isVideoReady = false;
    });

    final crearControlador = () {
      final bool esModoLocal = audioProvider.isLocalMode;
      
      _ytController = YoutubePlayerController(
        initialVideoId: videoId,
        flags: YoutubePlayerFlags(
          autoPlay: true,
          mute: !esModoLocal,
          disableDragSeek: true,
          loop: false,
          isLive: false,
          forceHD: true,
          enableCaption: false,
          hideControls: !esModoLocal,
          hideThumbnail: true,
        ),
      );
      
      _ytController!.addListener(() {
         if (esModoLocal && _ytController!.value.isReady) {
            final duracion = _ytController!.metadata.duration.inSeconds.toDouble();
            final posicion = _ytController!.value.position.inSeconds.toDouble();
            
            if (duracion > 0) {
               audioProvider.actualizarProgresoDesdeLocal(posicion, duracion);
            }
         }
         
         if (_ytController!.value.isReady && esModoLocal) {
            _ytController!.setVolume(audioProvider.volume.toInt());
         } else if (_ytController!.value.isReady && !esModoLocal) {
            _ytController!.mute();
            _ytController!.setVolume(0);
         }
         
         // === EL CAMBIO CRUCIAL ESTÁ AQUÍ ===
         if (_ytController!.value.playerState == PlayerState.playing && !_isVideoReady) {
            setState(() {
              _isVideoReady = true;
            });
            if (!audioProvider.isBackgroundAudioActive) {
              audioProvider.setPlayingState(true);
            }
         } else if (_ytController!.value.playerState == PlayerState.paused) {
            if (!audioProvider.isBackgroundAudioActive) {
              audioProvider.setPlayingState(false);
            }
         }
         
         if (esModoLocal && _ytController!.value.playerState == PlayerState.ended) {
           if (!audioProvider.isBackgroundAudioActive) {
             audioProvider.nextTrack();
           }
         }
      });
      
      audioProvider.setGlobalController(_ytController);
      setState(() {});
    };
    
    if (_ytController != null) {
      final viejoControlador = _ytController;
      _ytController = null;
      setState(() {});
      Future.delayed(const Duration(milliseconds: 100), () {
        viejoControlador?.dispose();
        crearControlador();
      });
    } else {
      crearControlador();
    }
  }

  void _handlePlayPause(AudioProvider provider) {
    if (provider.isLocalMode && _ytController != null) {
      final state = _ytController!.value.playerState;
      if (state == PlayerState.playing) {
        _ytController!.pause();
        provider.setPlayingState(false);
      } else {
        _ytController!.play();
        provider.setPlayingState(true);
      }
    } else {
      provider.togglePlayPause();
    }
  }

  void _handlePrevious(AudioProvider provider) {
    if (provider.isLocalMode && _ytController != null) {
      _ytController!.seekTo(const Duration(seconds: 0));
      provider.seekTo(0);
    } else {
      provider.previousTrack();
    }
  }

  void _handleNext(AudioProvider provider) {
    provider.nextTrack();
  }

  void _handleSeek(AudioProvider provider, double val) {
    if (provider.isLocalMode && _ytController != null) {
      _ytController!.seekTo(Duration(seconds: val.round()));
    }
    provider.seekTo(val);
  }

  void _mostrarFeedback(String mensaje, {IconData? icono}) {
    final navContext = navigatorKey.currentContext!;
    ScaffoldMessenger.of(navContext).hideCurrentSnackBar();
    ScaffoldMessenger.of(navContext).showSnackBar(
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

  String _formatearTiempo(double seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds.toInt() % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  void _mostrarVolumen(BuildContext context, AudioProvider provider) {
    showModalBottomSheet(
      context: navigatorKey.currentContext!,
      backgroundColor: const Color(0xFF1A1A2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => ModalVolumen(provider: provider),
    );
  }

  void _mostrarCola(BuildContext context) {
    showModalBottomSheet(
      context: navigatorKey.currentContext!,
      backgroundColor: const Color(0xFF1A1A2E),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const ColaReproduccionSheet(),
    );
  }

  @override
  void dispose() {
    _ytController?.dispose();
    _letrasScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AudioProvider>(
      builder: (context, provider, _) {
        if (provider.currentTrack == null || !provider.isLocalMode) {
          return const SizedBox.shrink();
        }

        final String currentVideoId = provider.currentTrack?.videoId ?? '';

        if (currentVideoId.isNotEmpty && _videoIdActual != currentVideoId) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _cargarVideoFondo(currentVideoId);
          });
        }

        return Miniplayer(
          minHeight: 70,
          maxHeight: MediaQuery.of(context).size.height,
          controller: _miniplayerController,
          valueNotifier: _expandProgress,
          builder: (height, percentage) {
            final isMini = percentage < 0.1;

            return ClipRect(
              child: Stack(
                children: [
                  // 1. REPRODUCTOR YOUTUBE SIEMPRE EN EL ÁRBOL
                  // Esto evita que la música se detenga o reinicie al minimizar
                  if (provider.isLocalMode && currentVideoId.isNotEmpty && _ytController != null)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 300),
                          opacity: (!isMini && _videoFondoActivo && _isVideoReady) ? 1.0 : 0.0,
                          child: Transform.scale(
                            scale: 1.8,
                            child: FittedBox(
                              fit: BoxFit.cover,
                              child: SizedBox(
                                height: MediaQuery.of(context).size.height,
                                width: MediaQuery.of(context).size.height * (16 / 9),
                                child: YoutubePlayer(
                                  key: ValueKey('yt_player_bg_$currentVideoId'),
                                  controller: _ytController!,
                                  showVideoProgressIndicator: false,
                                  progressIndicatorColor: Colors.transparent,
                                  bufferIndicator: const SizedBox(),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                  // 2. VISTA EXPANDIDA CON OVERFLOW PROTEGIDO
                  if (percentage > 0.05)
                    Positioned.fill(
                      child: Opacity(
                        opacity: percentage.clamp(0.0, 1.0),
                        child: OverflowBox(
                          maxHeight: MediaQuery.of(context).size.height,
                          alignment: Alignment.topCenter,
                          child: _buildFullPlayerUI(provider, currentVideoId),
                        ),
                      ),
                    ),

                  // 3. VISTA MINIMIZADA
                  if (percentage < 0.95)
                    Positioned.fill(
                      child: Opacity(
                        opacity: (1.0 - (percentage * 5)).clamp(0.0, 1.0),
                        child: _buildMiniPlayer(provider),
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildMiniPlayer(AudioProvider provider) {
    return Container(
      height: 70,
      color: const Color(0xFF1A1A2E),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _expandToFull(),
          child: Row(
            children: [
              Container(
                width: 70,
                height: 70,
                color: Colors.black,
                child: provider.currentVideoThumbnail.isNotEmpty
                    ? Image.network(
                        provider.currentVideoThumbnail,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Icon(Icons.music_note, color: Colors.white38),
                      )
                    : const Icon(Icons.music_note, color: Colors.white38),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        provider.currentTrack?.title ?? 'Sin título',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              provider.currentTrack?.author ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.6),
                                fontSize: 12,
                              ),
                            ),
                          ),
                          // Indicador de background audio
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                            decoration: BoxDecoration(
                              color: provider.isBackgroundAudioActive 
                                  ? Colors.green.withOpacity(0.3) 
                                  : Colors.red.withOpacity(0.3),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              provider.isBackgroundAudioActive ? 'BG' : 'NO-BG',
                              style: TextStyle(
                                color: provider.isBackgroundAudioActive 
                                    ? Colors.green 
                                    : Colors.red,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                icon: Icon(
                  provider.isPlayingMusic ? Icons.pause : Icons.play_arrow,
                  color: Colors.white,
                ),
                onPressed: () => _handlePlayPause(provider),
              ),
              IconButton(
                icon: const Icon(Icons.skip_next, color: Colors.white),
                onPressed: () => _handleNext(provider),
              ),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    );
  }

  // Interfaz de pantalla completa separada del WebView
  Widget _buildFullPlayerUI(AudioProvider provider, String currentVideoId) {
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

    return Material(
      color: _videoFondoActivo ? Colors.transparent : const Color(0xFF0F0F1A),
      child: Stack(
        children: [
          if (_videoFondoActivo)
            Positioned.fill(
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 300),
                opacity: !_mostrarLetra ? 1.0 : 0.0,
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                  child: Container(color: const Color(0xFF0F0F1A).withOpacity(0.4)),
                ),
              ),
            ),
            
          if (!_videoFondoActivo && thumbnail.isNotEmpty)
            Positioned.fill(
              child: Opacity(
                opacity: 0.15,
                child: Image.network(
                  thumbnail,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox(),
                ),
              ),
            ),
            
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
                            const Color(0xFF0F0F1A).withOpacity(0.2),
                            const Color(0xFF0F0F1A).withOpacity(0.6),
                            const Color(0xFF0F0F1A),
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
          
          SafeArea(
            child: Column(
              children: [
                BarraSuperiorPlayer(
                  mostrarLetra: _mostrarLetra,
                  videoFondoActivo: _videoFondoActivo,
                  onToggleLetra: () => setState(() => _mostrarLetra = !_mostrarLetra),
                  onToggleVideoFondo: () {
                    setState(() => _videoFondoActivo = !_videoFondoActivo);
                    _guardarPreferenciaVideoFondo(_videoFondoActivo);
                  },
                  onVolver: () => _miniplayerController.animateToHeight(state: PanelState.MIN),
                  onAbrirAjustes: () => Navigator.push(
                    navigatorKey.currentContext!,
                    MaterialPageRoute(builder: (_) => const PlayerSettingsScreen()),
                  ),
                  onMostrarFeedback: _mostrarFeedback,
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: _mostrarLetra
                        ? LetrasSincronizadas(
                            key: ValueKey('letras_$currentVideoId'),
                            provider: provider,
                            current: current,
                            scrollController: _letrasScrollController,
                          )
                        : Column(
                            key: ValueKey('PlayerControls_$thumbnail'),
                            children: [
                              const Spacer(flex: 1),
                              PortadaPlayer(thumbnail: thumbnail),
                              const SizedBox(height: 20),
                              BotonesValoracion(
                                valoracion: valoracion,
                                isLoggedIn: provider.isLoggedIn,
                                onLike: () async {
                                  final ok = await provider.darLikeActual();
                                  if (ok) {
                                    final estado = provider.valoracionActual;
                                    _mostrarFeedback(estado == 'like' ? 'Me gusta marcado' : 'Valoracion eliminada', icono: Icons.thumb_up_alt);
                                  }
                                },
                                onDislike: () async {
                                  final ok = await provider.darDislikeActual();
                                  if (ok) {
                                    final estado = provider.valoracionActual;
                                    _mostrarFeedback(estado == 'dislike' ? 'No me gusta marcado' : 'Valoracion eliminada', icono: Icons.thumb_down_alt);
                                  }
                                },
                                onMostrarFeedback: _mostrarFeedback,
                              ),
                              const SizedBox(height: 10),
                              InfoCancionPlayer(title: title, author: author),
                              const SizedBox(height: 25),
                              BarraProgresoPlayer(
                                current: current,
                                total: total,
                                onSeek: (val) => _handleSeek(provider, val),
                                formatearTiempo: _formatearTiempo,
                              ),
                              const SizedBox(height: 20),
                              ControlesPlayer(
                                isPlaying: isPlaying,
                                repeatMode: repeatMode,
                                onPlayPause: () => _handlePlayPause(provider),
                                onPrevious: () => _handlePrevious(provider),
                                onNext: () => _handleNext(provider),
                                onRepeat: () => provider.toggleRepeatMode(),
                                onMostrarFeedback: _mostrarFeedback,
                              ),
                              const SizedBox(height: 20),
                              BarraInferiorPlayer(
                                autoplaySugeridas: provider.autoplaySugeridas,
                                onToggleAutoplay: () => provider.toggleAutoplaySugeridas(),
                                onMostrarVolumen: () => _mostrarVolumen(context, provider),
                                onMostrarCola: () => _mostrarCola(context),
                                onMostrarFeedback: _mostrarFeedback,
                              ),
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
  }
}