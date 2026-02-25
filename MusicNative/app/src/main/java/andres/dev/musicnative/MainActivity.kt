package andres.dev.musicnative

import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.ui.Modifier
import androidx.activity.viewModels
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import andres.dev.musicnative.service.MusicService
import andres.dev.musicnative.service.PlaybackServiceConnection
import andres.dev.musicnative.ui.screens.HomeScreen
import andres.dev.musicnative.ui.screens.LocalMusicScreen
import andres.dev.musicnative.ui.screens.SettingsScreen
import andres.dev.musicnative.ui.theme.MusicNativeTheme
import andres.dev.musicnative.ui.viewmodels.ThemeViewModel
import andres.dev.musicnative.ui.viewmodels.ThemeViewModelFactory
import andres.dev.musicnative.utils.ThemePreferences
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController

class MainActivity : ComponentActivity() {

    private lateinit var playbackServiceConnection: PlaybackServiceConnection

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()

        // ViewModel Instantiation
        val themePreferences = ThemePreferences(this)
        val themeViewModel: ThemeViewModel by viewModels { ThemeViewModelFactory(themePreferences) }

        // Iniciar servicio en primer plano si es necesario, o simplemente inicializar la conexión
        startService(Intent(this, MusicService::class.java))
        playbackServiceConnection = PlaybackServiceConnection(this)

        setContent {
            val navController = rememberNavController()
            val themeState by themeViewModel.themeState.collectAsState()

            MusicNativeTheme(themeState = themeState) {
                Surface(
                    modifier = Modifier.fillMaxSize(),
                    color = MaterialTheme.colorScheme.background
                ) {
                    NavHost(navController = navController, startDestination = "home") {
                        composable("home") {
                            HomeScreen(navController = navController, playbackConnection = playbackServiceConnection)
                        }
                        composable("local_music") {
                            LocalMusicScreen(playbackConnection = playbackServiceConnection)
                        }
                        composable("settings") {
                            SettingsScreen(navController = navController, themeViewModel = themeViewModel)
                        }
                    }
                }
            }
        }
    }

    override fun onDestroy() {
        super.onDestroy()
        playbackServiceConnection.release()
    }
}