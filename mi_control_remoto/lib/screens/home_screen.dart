import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mi_control_remoto/providers/audio_provider.dart';
import 'dart:ui';
import 'package:mi_control_remoto/services/discovery_service.dart';
import 'package:mi_control_remoto/widgets/equalizer_loading.dart';
import 'package:mi_control_remoto/screens/escanear_qr_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  final TextEditingController _ipController = TextEditingController();
  bool _isManualInputVisible = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = Provider.of<AudioProvider>(context, listen: false);
      if (!provider.isConnected) {
        provider.startDiscovery();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final audioProvider = Provider.of<AudioProvider>(context);

    return Scaffold(
      backgroundColor: const Color(0xFF0F0F1A),
      body: Stack(
        children: [
          // Fondo gradiente
          const Positioned.fill(
             child: DecoratedBox(
               decoration: BoxDecoration(
                 gradient: LinearGradient(
                   begin: Alignment.topLeft,
                   end: Alignment.bottomRight,
                   colors: [Color(0xFF0F0F1A), Color(0xFF1A1A2E)],
                 ),
               ),
             ),
          ),
          
          // Orbs decorativos
          Positioned(
            top: -100, left: -50,
            child: _buildGlowOrb(const Color(0xFF00C6FF)),
          ),
          Positioned(
            bottom: -100, right: -50,
            child: _buildGlowOrb(const Color(0xFF0072FF)),
          ),

          SafeArea(
            child: Column(
              children: [
                _buildHeader(context, audioProvider),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 500),
                    child: _buildContent(context, audioProvider),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context, AudioProvider provider) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Logo a la Izquierda
          Align(
            alignment: Alignment.centerLeft,
            child: Image.asset(
              'assets/LogoSinTexto.PNG',
              height: 40,
              fit: BoxFit.contain,
            ),
          ),

          // Título Centrado (Solo Texto)
          Align(
            alignment: Alignment.center,
            child: Text(
              'PlAud7',
              style: GoogleFonts.orbitron(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
                shadows: [
                  const BoxShadow(
                    color: Color(0xFF00C6FF),
                    blurRadius: 10,
                    offset: Offset(0, 0),
                  ),
                ],
              ),
            ),
          ),
          
          // Botón Perfil (Alineado a la derecha)
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.05),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withOpacity(0.1)),
              ),
              child: IconButton(
                icon: provider.isLoggedIn 
                  ? (provider.userAvatar.isNotEmpty
                      ? CircleAvatar(backgroundImage: NetworkImage(provider.userAvatar), radius: 16)
                      : const CircleAvatar(radius: 16, child: Icon(Icons.person, size: 20)))
                  : const Icon(Icons.person_outline, color: Color(0xFF00C6FF)),
                onPressed: () {
                  if (provider.isLoggedIn) {
                    showDialog(context: context, builder: (_) => AlertDialog(
                      backgroundColor: const Color(0xFF1A1A2E),
                      title: const Text('Cerrar Sesión', style: TextStyle(color: Colors.white)),
                      content: Text('¿Desconectar de ${provider.userName}?', style: const TextStyle(color: Colors.white70)),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
                        TextButton(onPressed: () {
                          provider.signOut();
                          Navigator.pop(context);
                        }, child: const Text('Salir', style: TextStyle(color: Colors.redAccent)))
                      ],
                    ));
                  } else {
                    provider.signInWithGoogle();
                  }
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(BuildContext context, AudioProvider provider) {
    if (provider.status == ConnectionStatus.connected) {
      return const Center(
        child: EqualizerLoading(),
      );
    } else if (provider.status == ConnectionStatus.waitingForApproval) {
      return _buildWaitingApprovalPanel(context);
    } else if (provider.status == ConnectionStatus.rejected) {
      return _buildRejectedPanel(context, provider);
    } else {
      return _buildDiscoveryPanel(context, provider);
    }
  }

  Widget _buildGlowOrb(Color color) {
    return Container(
      width: 300, height: 300,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withOpacity(0.15),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.4),
            blurRadius: 100,
            spreadRadius: 20,
          )
        ],
      ),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
        child: Container(),
      ),
    );
  }

  Widget _buildWaitingApprovalPanel(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const EqualizerLoading(),
          const SizedBox(height: 30),
          Text(
            "Esperando confirmación en PC...",
            style: TextStyle(
              color: Colors.white.withOpacity(0.9),
              fontSize: 18,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            "Revisa la pantalla de tu ordenador",
            style: TextStyle(
              color: Colors.white.withOpacity(0.5),
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRejectedPanel(BuildContext context, AudioProvider provider) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.block, color: Colors.redAccent, size: 60),
          const SizedBox(height: 20),
          const Text(
            "Conexión Rechazada",
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 30),
          _ScaleButton(
            onTap: () => provider.startDiscovery(), 
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 12),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white24),
                borderRadius: BorderRadius.circular(25),
              ),
              child: const Text("Intentar de nuevo", style: TextStyle(color: Colors.white)),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildDiscoveryPanel(BuildContext context, AudioProvider provider) {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 10),
          Text(
            "Conecta tu PC para comenzar",
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withOpacity(0.6),
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 40),

          const Text(
            "DISPOSITIVOS ENCONTRADOS",
            style: TextStyle(
              color: Color(0xFF00C6FF),
              fontSize: 12,
              letterSpacing: 2,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 15),

          // Always show Este dispositivo option first
          _buildLocalDeviceItem(provider),

          const SizedBox(height: 10),

          Expanded(
            child: provider.foundDevices.isEmpty
                ? Center(
                    child: provider.status == ConnectionStatus.searching
                        ? const EqualizerLoading(color: Colors.white24, width: 40, height: 25)
                        : Text(
                            "No se encontraron dispositivos PC",
                            style: TextStyle(color: Colors.white.withOpacity(0.3)),
                          ),
                  )
                : ListView.builder(
                    itemCount: provider.foundDevices.length,
                    itemBuilder: (context, index) {
                      final device = provider.foundDevices[index];
                      return _buildDeviceItem(device, provider);
                    },
                  ),
          ),

          const SizedBox(height: 20),

          _ScaleButton(
            onTap: provider.startDiscovery,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF00C6FF), Color(0xFF0072FF)],
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF00C6FF).withOpacity(0.3),
                    blurRadius: 20,
                    offset: const Offset(0, 5),
                  )
                ],
              ),
              child: Center(
                child: Text(
                  provider.status == ConnectionStatus.searching ? "ESCANEANDO..." : "ESCANEAR RED",
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Emparejar escaneando el QR de la PC (FEAT-04)
          _ScaleButton(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const EscanearQrScreen()),
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFF00C6FF)),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.qr_code_scanner, color: Color(0xFF00C6FF)),
                  SizedBox(width: 8),
                  Text(
                    'ESCANEAR QR DE LA PC',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),
          
          Center(
            child: TextButton(
              onPressed: () {
                setState(() {
                  _isManualInputVisible = !_isManualInputVisible;
                });
              },
              child: Text(
                _isManualInputVisible ? "Ocultar IP Manual" : "Ingresar IP Manualmente",
                style: TextStyle(color: Colors.white.withOpacity(0.5)),
              ),
            ),
          ),

          if (_isManualInputVisible) ...[
            const SizedBox(height: 10),
            TextField(
              controller: _ipController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(color: Colors.white, fontSize: 18),
              textAlign: TextAlign.center,
              decoration: InputDecoration(
                filled: true,
                fillColor: Colors.white.withOpacity(0.05),
                hintText: "192.168.1.XX",
                hintStyle: TextStyle(color: Colors.white.withOpacity(0.2)),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 20),
              ),
              onSubmitted: (value) => provider.connectFromInput(value),
            ),
            const SizedBox(height: 10),
            _ScaleButton(
              onTap: () => provider.connectFromInput(_ipController.text),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white24),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Center(
                  child: Text("CONECTAR MANUAL.", style: TextStyle(color: Colors.white)),
                ),
              ),
            ),
          ]
        ],
      ),
    );
  }

  Widget _buildDeviceItem(Device device, AudioProvider provider) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: _ScaleButton(
        onTap: () => provider.connectToDevice(device),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: Colors.white.withOpacity(0.1)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF00C6FF).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.computer, color: Color(0xFF00C6FF)),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      device.hostname,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      device.ip,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.5),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios, color: Colors.white24, size: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLocalDeviceItem(AudioProvider provider) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: _ScaleButton(
        onTap: () => provider.enableLocalMode(),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF00C6FF), Color(0xFF0072FF)],
            ),
            borderRadius: BorderRadius.circular(15),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF00C6FF).withOpacity(0.3),
                blurRadius: 15,
                offset: const Offset(0, 5),
              )
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.phone_android, color: Colors.white),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Este dispositivo',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      'Reproducir localmente en el móvil',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.7),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.play_arrow, color: Colors.white, size: 28),
            ],
          ),
        ),
      ),
    );
  }


}

class _ScaleButton extends StatefulWidget {
  final VoidCallback onTap;
  final Widget child;

  const _ScaleButton({required this.onTap, required this.child});

  @override
  State<_ScaleButton> createState() => _ScaleButtonState();
}

class _ScaleButtonState extends State<_ScaleButton> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 100));
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.95).animate(_controller);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _controller.forward(),
      onTapUp: (_) => _controller.reverse(),
      onTapCancel: () => _controller.reverse(),
      onTap: widget.onTap,
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: widget.child,
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
