import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/audio_provider.dart';
import '../widgets/cola_reproduccion_sheet.dart';
import '../widgets/player_components/barra_superior_player.dart';
import '../widgets/player_components/portada_player.dart';
import '../widgets/player_components/botones_valoracion.dart';
import '../widgets/player_components/info_cancion_player.dart';
import '../widgets/player_components/barra_progreso_player.dart';
import '../widgets/player_components/controles_player.dart';
import '../widgets/player_components/barra_inferior_player.dart';
import '../widgets/player_components/letras_sincronizadas_player.dart';
import '../widgets/equalizer_loading.dart';
import 'player_settings_screen_remote.dart';

class PlayerScreenRemote extends StatefulWidget {
  final String? initialVideoId;
  
  const PlayerScreenRemote({super.key, this.initialVideoId});

  @override
  State<PlayerScreenRemote> createState() => _PlayerScreenRemoteState();
}

class _PlayerScreenRemoteState extends State<PlayerScreenRemote> with WidgetsBindingObserver {
  bool _videoFondoActivo = false;
  bool _mostrarLetra = false;
  bool _isVideoReady = false;
  bool _datosCargados = false;
  YoutubePlayerController? _ytController;
  final ScrollController _letrasScrollController = ScrollController();
  int _ultimoVolumenSeteado = -1; // Para evitar llamar setVolume en cada frame
  
  String? _videoIdActual;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _cargarPreferenciaVideoFondo();
    _datosCargados = false;
    
    final provider = Provider.of<AudioProvider>(context, listen: false);
    
    // En modo local, cargar video inmediatamente si hay un track
    if (provider.isLocalMode && provider.currentTrack != null) {
      // Usar el videoId proporcionado o el del track actual
      final videoId = widget.initialVideoId ?? provider.currentTrack!.videoId;
      _cargarVideoFondo(videoId);
      _datosCargados = true;
    } else {
      // Si no hay track o no es modo local, pedir estado al PC
      if (!provider.isLocalMode) {
        provider.solicitarEstadoActual();
      }
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          setState(() {
            _datosCargados = true;
          });
        }
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final provider = Provider.of<AudioProvider>(context, listen: false);
      provider.solicitarEstadoActual();
      _datosCargados = false;
      Future.delayed(const Duration(milliseconds: 800), () {
        if (mounted) {
          setState(() {
            _datosCargados = true;
          });
        }
      });
    }
  }

  Future<void> _cargarPreferenciaVideoFondo() async {
    final prefs = await SharedPreferences.getInstance();
    final audioProvider = Provider.of<AudioProvider>(context, listen: false);
    
    // Cargar preferencia guardada - funciona tanto en modo local como remoto
    final savedPreference = prefs.getBool('videoFondoActivo');
    if (savedPreference != null) {
      _videoFondoActivo = savedPreference;
    } else {
      // Valor por defecto: true para modo local, false para remoto
      _videoFondoActivo = audioProvider.isLocalMode;
    }
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _guardarPreferenciaVideoFondo(bool valor) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('videoFondoActivo', valor);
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
      // En modo local, reiniciar la canción actual
      _ytController!.seekTo(const Duration(seconds: 0));
      provider.seekTo(0);
    } else {
      provider.previousTrack();
    }
  }

  void _handleNext(AudioProvider provider) {
    if (provider.isLocalMode) {
      provider.nextTrack();
      // El provider.nextTrack() llamará a playTrack que cargará el nuevo video
    } else {
      provider.nextTrack();
    }
  }

  void _handleSeek(AudioProvider provider, double val) {
    if (provider.isLocalMode && _ytController != null) {
      _ytController!.seekTo(Duration(seconds: val.round()));
    }
    provider.seekTo(val);
  }

  void _cargarVideoFondo(String videoId) {
    if (_videoIdActual == videoId) return;
    _videoIdActual = videoId;
    
    final audioProvider = Provider.of<AudioProvider>(context, listen: false);
    
    setState(() {
      _isVideoReady = false;
    });

    final crearControlador = () {
      // En modo local, reproducir con sonido; en modo normal, silenciar
      final bool esModoLocal = audioProvider.isLocalMode;
      
      _ytController = YoutubePlayerController(
        initialVideoId: videoId,
        flags: YoutubePlayerFlags(
          autoPlay: true,
          mute: !esModoLocal, // En modo local, no silenciar
          disableDragSeek: true,
          loop: false,
          isLive: false,
          forceHD: true,
          enableCaption: false,
          hideControls: !esModoLocal, // En modo local, mostrar controles
          hideThumbnail: true,
        ),
      );
      _ytController!.addListener(() {
         if (_ytController == null) return;
      
         // Reportar progreso al provider cada frame cuando es_ModoLocal
         if (esModoLocal && _ytController!.value.isReady) {
            final duracion = _ytController!.metadata.duration.inSeconds.toDouble();
            final posicion = _ytController!.value.position.inSeconds.toDouble();
            
            // Si el video todavía no tiene duración válida o no se ha cargado metadata (A veces muestra 0)
            if (duracion > 0) {
               audioProvider.actualizarProgresoDesdeLocal(posicion, duracion);
            }
         }
         
         if (_ytController!.value.isReady && esModoLocal) {
            final nuevoVol = audioProvider.volume.toInt();
            // Solo llamar setVolume si cambio para no saturar el listener
            if (nuevoVol != _ultimoVolumenSeteado) {
              _ultimoVolumenSeteado = nuevoVol;
              _ytController!.setVolume(nuevoVol);
            }
         } else if (_ytController!.value.isReady && !esModoLocal) {
            _ytController!.mute();
            _ytController!.setVolume(0);
         }
         if (_ytController!.value.playerState == PlayerState.playing && !_isVideoReady) {
            if (mounted) {
              setState(() {
                _isVideoReady = true;
              });
            }
         }
         
         // Detectar Fin de canción
         if (esModoLocal && _ytController!.value.playerState == PlayerState.ended) {
           audioProvider.nextTrack();
         }
      });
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

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ytController?.dispose();
    _letrasScrollController.dispose();
    super.dispose();
  }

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

  String _formatearTiempo(double seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds.toInt() % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  void _mostrarVolumen(BuildContext context, AudioProvider provider) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => ModalVolumen(provider: provider),
    );
  }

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

        final String currentVideoId = provider.currentTrack?.videoId ?? 
            (thumbnail.isNotEmpty ? RegExp(r'vi/([^/]+)/').firstMatch(thumbnail)?.group(1) ?? '' : '');

        // En modo local o con video fondo activo, cargar el video cuando cambie
        if ((_videoFondoActivo || provider.isLocalMode) && currentVideoId.isNotEmpty && _videoIdActual != currentVideoId) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _cargarVideoFondo(currentVideoId);
          });
        }

        if (!_datosCargados) {
          return Scaffold(
            backgroundColor: const Color(0xFF0F0F1A),
            body: Center(
              child: const EqualizerLoading(),
            ),
          );
        }

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Stack(
            children: [
              if (provider.isLocalMode && currentVideoId.isNotEmpty && _ytController != null) ...[
                Positioned.fill(
                  child: IgnorePointer(
                    child: Transform.scale(
                      scale: 1.8,
                      child: FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(
                          height: MediaQuery.of(context).size.height,
                          width: MediaQuery.of(context).size.height * (16 / 9),
                          child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 500),
                            opacity: (_videoFondoActivo && _isVideoReady) ? 1.0 : 0.0,
                            child: YoutubePlayer(
                              key: ValueKey('yt_player_$currentVideoId'),
                              controller: _ytController!,
                              showVideoProgressIndicator: false,
                              progressIndicatorColor: Colors.transparent,
                              bufferIndicator: const SizedBox(),
                              onReady: () {
                                if (!provider.isLocalMode) {
                                  _ytController!.setVolume(0);
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (_videoFondoActivo)
                  Positioned.fill(
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 300),
                      opacity: !_mostrarLetra ? 1.0 : 0.0,
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                        child: Container(
                          color: const Color(0xFF0F0F1A).withOpacity(0.4),
                        ),
                      ),
                    ),
                  ),
              ] else if (_videoFondoActivo && currentVideoId.isNotEmpty && _ytController != null) ...[
                 Positioned.fill(
                  child: IgnorePointer(
                    child: Transform.scale(
                      scale: 1.8,
                      child: FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(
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
                              bufferIndicator: const SizedBox(),
                              onReady: () {
                                _ytController!.setVolume(0); // Silenciar porque es PC
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 300),
                      opacity: !_mostrarLetra ? 1.0 : 0.0,
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                        child: Container(
                          color: const Color(0xFF0F0F1A).withOpacity(0.4),
                        ),
                      ),
                    ),
                  ),
              ],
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
                        if (_videoFondoActivo) {
                          String videoId = provider.currentTrack?.videoId ?? '';
                          if (videoId.isEmpty && provider.currentVideoThumbnail.isNotEmpty) {
                            videoId = RegExp(r'vi/([^/]+)/').firstMatch(provider.currentVideoThumbnail)?.group(1) ?? '';
                          }
                          if (videoId.isNotEmpty) _cargarVideoFondo(videoId);
                        } else {
                          // En modo local NO pausamos, porque pausar el video detiene la música
                          if (!provider.isLocalMode) {
                            _ytController?.pause();
                          }
                        }
                      },
                      onVolver: () => Navigator.pop(context),
                      onAbrirAjustes: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const PlayerSettingsScreenRemote()),
                      ),
                      onMostrarFeedback: _mostrarFeedback,
                    ),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        transitionBuilder: (Widget child, Animation<double> animation) {
                          return FadeTransition(opacity: animation, child: child);
                        },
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
                                        final nuevoEstado = provider.valoracionActual;
                                        _mostrarFeedback(
                                          nuevoEstado == 'like' ? 'Me gusta marcado' : 'Valoracion eliminada',
                                          icono: nuevoEstado == 'like' ? Icons.thumb_up_alt : Icons.remove_circle_outline,
                                        );
                                      }
                                    },
                                    onDislike: () async {
                                      final ok = await provider.darDislikeActual();
                                      if (ok) {
                                        final nuevoEstado = provider.valoracionActual;
                                        _mostrarFeedback(
                                          nuevoEstado == 'dislike' ? 'No me gusta marcado' : 'Valoracion eliminada',
                                          icono: nuevoEstado == 'dislike' ? Icons.thumb_down_alt : Icons.remove_circle_outline,
                                        );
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
      },
    );
  }
}
