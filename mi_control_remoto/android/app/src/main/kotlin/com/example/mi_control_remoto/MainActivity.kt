package com.example.mi_control_remoto

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Actividad principal. Extiende AudioServiceActivity para compartir el motor de
 * Flutter con el servicio de audio (audio_service) y añade el canal
 * "playaudio/sistema":
 * - Avisa a Dart cuando se desconectan los auriculares. No se usa audio_session
 *   para esto porque solo lo detecta pidiendo el foco de audio, y eso se lo
 *   quitaría al WebView que reproduce la música.
 * - Consulta y abre los ajustes de optimización de batería.
 */
class MainActivity : AudioServiceActivity() {

    companion object {
        private const val CANAL = "playaudio/sistema"
        private var canal: MethodChannel? = null
        private var receptorRegistrado = false
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Splash (FEAT-05): en Android 12+ el sistema funde el splash nativo con
        // la app al quitarlo, y a mitad del fundido la pantalla se oscurece. La
        // app dibuja debajo exactamente la misma imagen, así que se quita al
        // instante y el paso no se ve.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            splashScreen.setOnExitAnimationListener { vista -> vista.remove() }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val nuevoCanal = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CANAL)
        nuevoCanal.setMethodCallHandler { call, result ->
            when (call.method) {
                "bateriaExcluida" -> result.success(bateriaExcluida())
                "modeloDispositivo" -> result.success("${Build.MANUFACTURER} ${Build.MODEL}".trim())
                "abrirAjustesBateria" -> {
                    abrirAjustesBateria()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        canal = nuevoCanal
        registrarReceptorAuriculares()
    }

    /** Se registra una sola vez con el contexto de la aplicación: sigue activo
     *  aunque la actividad se destruya mientras suena la música. */
    private fun registrarReceptorAuriculares() {
        if (receptorRegistrado) return
        receptorRegistrado = true
        val receptor = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                if (intent.action == AudioManager.ACTION_AUDIO_BECOMING_NOISY) {
                    canal?.invokeMethod("auricularesDesconectados", null)
                }
            }
        }
        val filtro = IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            applicationContext.registerReceiver(receptor, filtro, Context.RECEIVER_NOT_EXPORTED)
        } else {
            applicationContext.registerReceiver(receptor, filtro)
        }
    }

    private fun bateriaExcluida(): Boolean {
        val energia = getSystemService(Context.POWER_SERVICE) as PowerManager
        return energia.isIgnoringBatteryOptimizations(packageName)
    }

    private fun abrirAjustesBateria() {
        val intentos = listOf(
            Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS),
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")),
        )
        for (intento in intentos) {
            try {
                startActivity(intento.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                return
            } catch (_: Exception) {
                // Probar con el siguiente
            }
        }
    }
}
