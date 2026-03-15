import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/audio_provider.dart';
import '../models/track_info.dart';

// Bottom sheet que muestra la cola de reproduccion y sugeridas
// En modo remoto, solicita los datos a la PC al abrirse
class ColaReproduccionSheet extends StatefulWidget {
  const ColaReproduccionSheet({super.key});

  @override
  State<ColaReproduccionSheet> createState() => _ColaReproduccionSheetState();
}

class _ColaReproduccionSheetState extends State<ColaReproduccionSheet> {
  @override
  void initState() {
    super.initState();
    // Solicitar datos actualizados a la PC al abrir el sheet
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<AudioProvider>();
      if (!provider.isLocalMode && provider.isConnected) {
        provider.solicitarColaYSugeridas();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AudioProvider>(
      builder: (context, provider, _) {
        final queue = provider.queue;
        final currentIdx = provider.currentIndex;
        final sugeridas = provider.suggestedTracks;
        final esRemoto = !provider.isLocalMode && provider.isConnected;

        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          minChildSize: 0.3,
          maxChildSize: 0.9,
          expand: false,
          builder: (_, scrollController) {
            return Container(
              decoration: const BoxDecoration(
                color: Color(0xFF1A1A2E),
                borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
              ),
              child: Column(
                children: [
                  // --- HEADER FIJO ---
                  const SizedBox(height: 12),
                  Container(
                    width: 40, height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Cola de Reproduccion',
                        style: GoogleFonts.rajdhani(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (esRemoto) ...[
                        const SizedBox(width: 8),
                        // Indicador de que los datos vienen de la PC
                        Tooltip(
                          message: 'Sincronizado con la PC',
                          child: Icon(Icons.computer, color: const Color(0xFF00C6FF), size: 16),
                        ),
                        const SizedBox(width: 4),
                        // Boton actualizar
                        GestureDetector(
                          onTap: () => provider.solicitarColaYSugeridas(),
                          child: const Icon(Icons.refresh, color: Colors.white38, size: 18),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Toggle autoplay sugeridas
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.auto_awesome,
                          color: provider.autoplaySugeridas
                              ? const Color(0xFFFF6B9D)
                              : Colors.white24,
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Text('Autoplay sugeridas',
                          style: TextStyle(
                            color: provider.autoplaySugeridas
                                ? const Color(0xFFFF6B9D)
                                : Colors.white38,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          height: 28,
                          child: Switch(
                            value: provider.autoplaySugeridas,
                            onChanged: (_) => provider.toggleAutoplaySugeridas(),
                            activeColor: const Color(0xFFFF6B9D),
                            inactiveThumbColor: Colors.white24,
                            inactiveTrackColor: Colors.white12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(color: Colors.white12),

                  // --- SCROLLABLE CONTENT ---
                  Expanded(
                    child: CustomScrollView(
                      controller: scrollController,
                      slivers: [
                        // 1. HEADER COLA
                        if (queue.isNotEmpty)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.only(left: 16, right: 16, top: 0, bottom: 8),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  _buildSeccionTitulo('En cola', Icons.queue_music, const Color(0xFF00C6FF)),
                                  TextButton.icon(
                                    onPressed: () => provider.clearQueue(),
                                    icon: const Icon(Icons.delete_sweep, color: Colors.white54, size: 16),
                                    label: Text('Limpiar', style: GoogleFonts.rajdhani(color: Colors.white54, fontWeight: FontWeight.bold)),
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 8), 
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      minimumSize: Size.zero,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        
                        // 2. LISTA REORDENABLE (Solo la cola)
                        if (queue.isNotEmpty)
                          SliverReorderableList(
                            itemCount: queue.length,
                            onReorder: (oldIndex, newIndex) {
                              // reorderQueue se encarga del ajuste +/- 1
                              provider.reorderQueue(oldIndex, newIndex);
                            },
                            proxyDecorator: (child, index, animation) {
                              return Material(
                                color: Colors.transparent,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1A1A2E).withOpacity(0.95),
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: const [
                                      BoxShadow(color: Colors.black45, blurRadius: 10, spreadRadius: 2)
                                    ],
                                    border: Border.all(color: Colors.white10),
                                  ),
                                  child: child,
                                ),
                              );
                            },
                            itemBuilder: (context, index) {
                              final track = queue[index];
                              return ReorderableDelayedDragStartListener(
                                key: ObjectKey(track),
                                index: index,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  child: _buildTrackTile(
                                    track: track,
                                    estaReproduciendo: index == currentIdx,
                                    onTap: () {
                                      if (index != currentIdx) provider.playTrack(queue[index]);
                                    },
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (index == currentIdx)
                                          const Padding(
                                            padding: EdgeInsets.only(right: 8),
                                            child: Icon(Icons.equalizer, color: Color(0xFF00C6FF), size: 20),
                                          ),
                                        IconButton(
                                          icon: const Icon(Icons.close, color: Colors.white24, size: 18),
                                          onPressed: () => provider.removeFromQueue(index),
                                        ),
                                        const SizedBox(width: 6),
                                        // Arrastre deshabilitado en modo remoto (la PC confirma reorden)
                                        ReorderableDragStartListener(
                                          index: index,
                                          child: const Icon(Icons.drag_handle, color: Colors.white24, size: 20),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        
                        // 3. EMPTY STATE COLA
                        if (queue.isEmpty)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.all(30),
                              child: Center(
                                child: Text(
                                  esRemoto ? 'Cargando cola de la PC...' : 'La cola esta vacia',
                                  style: const TextStyle(color: Colors.white38),
                                ),
                              ),
                            ),
                          ),

                        // 4. FOOTER RECOMENDADAS
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const SizedBox(height: 24),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    _buildSeccionTitulo('Recomendadas', Icons.auto_awesome, const Color(0xFFFF6B9D)),
                                    TextButton.icon(
                                      onPressed: provider.fetchingSugeridas ? null : () => provider.recargarSugeridas(),
                                      icon: provider.fetchingSugeridas 
                                          ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white54))
                                          : const Icon(Icons.shuffle, color: Colors.white54, size: 16),
                                      label: Text('Aleatorio', style: GoogleFonts.rajdhani(color: Colors.white54, fontWeight: FontWeight.bold)),
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 8), 
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                        minimumSize: Size.zero,
                                      ),
                                    )
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  provider.autoplaySugeridas
                                      ? esRemoto 
                                          ? 'La PC las reproducira automaticamente'
                                          : 'Se reproduciran al terminar la cola'
                                      : 'Activa autoplay para reproducir automaticamente',
                                  style: const TextStyle(color: Colors.white24, fontSize: 11),
                                ),
                                const SizedBox(height: 12),
                                if (provider.fetchingSugeridas)
                                  const Padding(
                                    padding: EdgeInsets.all(20),
                                    child: Center(
                                      child: SizedBox(
                                        width: 24, height: 24,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Color(0xFFFF6B9D),
                                        ),
                                      ),
                                    ),
                                  ),
                                if (!provider.fetchingSugeridas && sugeridas.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.all(20),
                                    child: Center(
                                      child: Text(
                                        esRemoto ? 'La PC esta generando sugerencias...' : 'Sin sugerencias aun',
                                        style: const TextStyle(color: Colors.white38),
                                      ),
                                    ),
                                  ),
                                ...sugeridas.map((track) {
                                  return _buildTrackTile(
                                    track: track,
                                    estaReproduciendo: false,
                                    colorAccent: const Color(0xFFFF6B9D),
                                    onTap: () => provider.playTrack(track),
                                    trailing: IconButton(
                                      icon: const Icon(Icons.add_circle_outline, color: Color(0xFFFF6B9D), size: 22),
                                      onPressed: () => provider.addToQueue(track),
                                    ),
                                  );
                                }),
                                const SizedBox(height: 30),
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
      },
    );
  }

  // Titulo de seccion
  Widget _buildSeccionTitulo(String titulo, IconData icono, Color color) {
    return Row(
      children: [
        Icon(icono, color: color, size: 18),
        const SizedBox(width: 8),
        Text(titulo,
          style: GoogleFonts.rajdhani(
            color: color,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  // Tile reutilizable para tracks
  Widget _buildTrackTile({
    required TrackInfo track,
    required bool estaReproduciendo,
    required VoidCallback onTap,
    Widget? trailing,
    Color colorAccent = const Color(0xFF00C6FF),
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: estaReproduciendo
            ? colorAccent.withOpacity(0.1)
            : Colors.white.withOpacity(0.03),
        borderRadius: BorderRadius.circular(12),
        border: estaReproduciendo
            ? Border.all(color: colorAccent.withOpacity(0.3))
            : Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: ListTile(
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: 50, height: 50,
            child: track.thumbnailUrl.isNotEmpty
                ? Image.network(
                    track.thumbnailUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _buildPlaceholder(),
                  )
                : _buildPlaceholder(),
          ),
        ),
        title: Text(
          track.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.rajdhani(
            color: estaReproduciendo ? colorAccent : Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(
          track.author,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: estaReproduciendo
                ? colorAccent.withOpacity(0.6)
                : Colors.white38,
            fontSize: 12,
          ),
        ),
        trailing: trailing,
        onTap: onTap,
      ),
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      color: const Color(0xFF1A1A2E),
      child: const Icon(Icons.music_note, color: Colors.white38),
    );
  }
}
