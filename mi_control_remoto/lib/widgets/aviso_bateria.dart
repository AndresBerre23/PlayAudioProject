import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/sistema_service.dart';

/// Explica cómo evitar que Android cierre la app en segundo plano para ahorrar
/// batería (MEJ-11). Algunos fabricantes (Honor, Huawei, Xiaomi...) lo hacen
/// aunque haya un servicio de música en marcha.
Future<void> mostrarAvisoBateria(BuildContext context) {
  final estiloTexto = GoogleFonts.rajdhani(color: Colors.white70, fontSize: 15, height: 1.3);
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: const Color(0xFF1A1A2E),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(
        'Música con la app cerrada',
        style: GoogleFonts.rajdhani(color: Colors.white, fontWeight: FontWeight.bold),
      ),
      content: SingleChildScrollView(
        child: Text(
          'Para que la música no se corte al salir de la app o bloquear la pantalla, '
          'Android no debe cerrar PlayAudio para ahorrar batería.\n\n'
          '1. Pulsa «Abrir ajustes».\n'
          '2. Busca PlayAudio y elige «Sin restricciones» o «No optimizar».\n\n'
          'En teléfonos Honor o Huawei revisa también Ajustes › Batería › '
          'Inicio de aplicaciones: desactiva «Gestionar automáticamente» para '
          'PlayAudio y deja activadas sus opciones.',
          style: estiloTexto,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Ahora no', style: TextStyle(color: Colors.white54)),
        ),
        TextButton(
          onPressed: () {
            Navigator.of(dialogContext).pop();
            SistemaService.abrirAjustesBateria();
          },
          child: const Text('Abrir ajustes', style: TextStyle(color: Color(0xFF00C6FF))),
        ),
      ],
    ),
  );
}
