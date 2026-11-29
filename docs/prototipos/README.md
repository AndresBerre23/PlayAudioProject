# Prototipos

Código usado en investigaciones. **No forma parte de las apps.** Se guarda como referencia para implementar lo decidido. Ver [DECISION_MOTOR_AUDIO.md](../DECISION_MOTOR_AUDIO.md).

| Archivo | Qué es |
|---|---|
| `webview_audio_main.dart` | `lib/main.dart` de una app Flutter mínima: `audio_service` + `InAppWebView` con la IFrame API de YouTube. Reproduce un video y escribe en logcat `[PROTO] estado=… t=…` cada 5 s. |
| `webview_audio_AndroidManifest.xml` | Manifest de esa app (permisos y servicio de `audio_service`). La actividad principal extiende `AudioServiceActivity`. |
| `clientes_youtube_explode.dart` | Script de consola (Dart) que compara los clientes de `youtube_explode_dart` pidiendo 256 KB al inicio, a la mitad y al final del audio de cada video. |

## Cómo reproducir el prototipo de audio

1. `flutter create --org com.claude.prueba --project-name prueba_webview_audio --platforms android prueba_webview_audio`
2. Copiar `webview_audio_main.dart` a `lib/main.dart` y el manifest a `android/app/src/main/AndroidManifest.xml`. Hacer que `MainActivity.kt` extienda `com.ryanheise.audioservice.AudioServiceActivity`.
3. En `pubspec.yaml`: `flutter_inappwebview: 6.1.5` y `audio_service: 0.18.18`. En `android/app/build.gradle.kts`: `ndkVersion = "27.0.12077973"`.
4. `flutter build apk --debug`, instalar, abrir, pulsar inicio y seguir `adb logcat -s flutter:I`.
