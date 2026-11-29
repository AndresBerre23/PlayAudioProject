import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../providers/audio_provider.dart';

/// Escanea el QR que muestra la app de PC (FEAT-04) y empareja con su código
/// de un solo uso: la PC acepta sin pedir confirmación y entrega un token.
class EscanearQrScreen extends StatefulWidget {
  const EscanearQrScreen({super.key});

  @override
  State<EscanearQrScreen> createState() => _EscanearQrScreenState();
}

class _EscanearQrScreenState extends State<EscanearQrScreen> {
  final MobileScannerController _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );
  bool _procesado = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _alDetectar(BarcodeCapture captura) {
    if (_procesado) return;
    for (final codigo in captura.barcodes) {
      final texto = codigo.rawValue;
      if (texto == null) continue;
      final provider = Provider.of<AudioProvider>(context, listen: false);
      if (provider.conectarDesdeQr(texto)) {
        _procesado = true;
        Navigator.of(context).pop();
        return;
      }
      setState(() => _error = 'Ese QR no es de PlayAudio');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text('Escanear QR de la PC'),
      ),
      body: Stack(
        children: [
          MobileScanner(controller: _controller, onDetect: _alDetectar),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              color: Colors.black54,
              padding: const EdgeInsets.all(16),
              child: Text(
                _error ??
                    'En la PC abre «ESTADO» y apunta la cámara al código QR.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _error != null ? Colors.orangeAccent : Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
