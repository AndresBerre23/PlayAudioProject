import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:audio_service/audio_service.dart';
import 'providers/audio_provider.dart';
import 'services/audio_player_handler.dart';
import 'screens/home_screen.dart';
import 'widgets/global_player.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

late AudioHandler audioHandler;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // inicializacion audio service
  audioHandler = await AudioService.init<AudioPlayerHandler>(
    builder: () => AudioPlayerHandler(),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.miapp.playaudio.channel.audio',
      androidNotificationChannelName: 'Reproducción de música',
      androidNotificationOngoing: true,
      androidShowNotificationBadge: true,
      notificationColor: Color(0xFF0F0F1A),
    ),
  );
  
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
        // inyeccion reproductor global con overlay
        builder: (context, child) {
          return Stack(
            children: [
              child!,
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
            ],
          );
        },
        home: const HomeScreen(),
      ),
    );
  }
}