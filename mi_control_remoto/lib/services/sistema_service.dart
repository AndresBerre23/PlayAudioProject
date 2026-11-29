import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Funciones del sistema Android que implementa MainActivity.kt.
class SistemaService {
  static const _canal = MethodChannel('playaudio/sistema');

  /// Se llama cuando se desconectan los auriculares (ACTION_AUDIO_BECOMING_NOISY).
  static VoidCallback? onAuricularesDesconectados;

  static void iniciar() {
    _canal.setMethodCallHandler((call) async {
      if (call.method == 'auricularesDesconectados') {
        debugPrint('[Sistema] Auriculares desconectados');
        onAuricularesDesconectados?.call();
      }
    });
  }

  /// Fabricante y modelo del teléfono (por ejemplo "HONOR LLY-NX3").
  static Future<String> modeloDispositivo() async {
    try {
      return await _canal.invokeMethod<String>('modeloDispositivo') ?? 'Teléfono';
    } catch (_) {
      return 'Teléfono';
    }
  }

  /// `true` si la app ya está excluida de la optimización de batería.
  static Future<bool> bateriaExcluida() async {
    try {
      return await _canal.invokeMethod<bool>('bateriaExcluida') ?? true;
    } catch (e) {
      debugPrint('[Sistema] No se pudo consultar la batería: $e');
      return true;
    }
  }

  /// Abre los ajustes de optimización de batería (o los de la app, si no existen).
  static Future<void> abrirAjustesBateria() async {
    try {
      await _canal.invokeMethod('abrirAjustesBateria');
    } catch (e) {
      debugPrint('[Sistema] No se pudieron abrir los ajustes de batería: $e');
    }
  }
}
