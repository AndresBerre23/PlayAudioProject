import 'package:flutter/material.dart';

class BotonesValoracion extends StatelessWidget {
  final String valoracion;
  final bool isLoggedIn;
  final VoidCallback onLike;
  final VoidCallback onDislike;
  final Function(String, {IconData? icono}) onMostrarFeedback;

  const BotonesValoracion({
    super.key,
    required this.valoracion,
    required this.isLoggedIn,
    required this.onLike,
    required this.onDislike,
    required this.onMostrarFeedback,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildBoton(
          icono: valoracion == 'dislike' ? Icons.thumb_down_alt : Icons.thumb_down_alt_outlined,
          color: valoracion == 'dislike' ? const Color(0xFFFF6B6B) : Colors.white38,
          onPressed: () {
            if (!isLoggedIn) {
              onMostrarFeedback('Inicia sesion para valorar', icono: Icons.login);
              return;
            }
            onDislike();
          },
        ),
        const SizedBox(width: 30),
        _buildBoton(
          icono: valoracion == 'like' ? Icons.thumb_up_alt : Icons.thumb_up_alt_outlined,
          color: valoracion == 'like' ? const Color(0xFF00C6FF) : Colors.white38,
          onPressed: () {
            if (!isLoggedIn) {
              onMostrarFeedback('Inicia sesion para valorar', icono: Icons.login);
              return;
            }
            onLike();
          },
        ),
      ],
    );
  }

  Widget _buildBoton({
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
}
