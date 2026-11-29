import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:audio_service/audio_service.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'providers/audio_provider.dart';
import 'services/motor_youtube.dart';
import 'services/sistema_service.dart';
import 'services/youtube_audio_handler.dart';
import 'screens/home_screen.dart';
import 'widgets/global_player.dart';
import 'widgets/splash_animado.dart';


final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// Motor de audio del modo local (reproductor oficial de YouTube en un WebView).
final MotorYoutube motorYoutube = MotorYoutube();

late YoutubeAudioHandler audioHandler;


Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  // El splash nativo sigue hasta que el animado empieza a pintar (FEAT-05)
  FlutterNativeSplash.preserve(widgetsBinding: binding);
  // El video del splash empieza a cargar ya, en paralelo con lo de abajo
  VideoSplash.precargar();

  audioHandler = await AudioService.init<YoutubeAudioHandler>(
    builder: () => YoutubeAudioHandler(motorYoutube),
    config: AudioServiceConfig(
      androidNotificationChannelId: 'com.example.mi_control_remoto.channel.audio',
      androidNotificationChannelName: 'Reproducción de música',
      androidNotificationOngoing: false,
      // El servicio sigue en primer plano aunque se pause: si se soltara y
      // volviera a arrancar con la app en el fondo, Android 16 silenciaría el audio.
      androidStopForegroundOnPause: false,
      androidShowNotificationBadge: true,
      notificationColor: const Color(0xFF0F0F1A),
    ),
  );

  // Pausar al desconectar los auriculares (MEJ-06)
  SistemaService.iniciar();
  SistemaService.onAuricularesDesconectados = () {
    if (audioHandler.playbackState.value.playing) audioHandler.pause();
  };

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AudioProvider(audioHandler: audioHandler)),
      ],
      child: MaterialApp(
        navigatorKey: navigatorKey,
        title: 'PlayAudio',
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark().copyWith(
          scaffoldBackgroundColor: Colors.black,
          colorScheme: const ColorScheme.dark(
            primary: Colors.cyanAccent,
            secondary: Colors.purpleAccent,
          ),
        ),
        // Encima de la navegación: el motor de YouTube (siempre en el árbol,
        // invisible salvo con el video de fondo) y el reproductor global.
        builder: (context, child) {
          return Stack(
            children: [
              child!,
              CapaMotorYoutube(motor: motorYoutube),
              Overlay(
                initialEntries: [
                  OverlayEntry(
                    builder: (context) => const Align(
                      alignment: Alignment.bottomCenter,
                      child: GlobalPlayer(),
                    ),
                  ),
                ],
              ),
              // Splash animado encima de todo mientras la app arranca debajo
              const Positioned.fill(child: SplashAnimado()),
            ],
          );
        },
        home: const HomeScreen(),
      ),
    );
  }
}
