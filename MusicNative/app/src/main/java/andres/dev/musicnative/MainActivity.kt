package andres.dev.musicnative

import andres.dev.musicnative.service.MusicService
import andres.dev.musicnative.service.PlaybackServiceConnection
import andres.dev.musicnative.ui.screens.*
import andres.dev.musicnative.ui.screens.HomeScreen
import andres.dev.musicnative.ui.screens.LocalMusicScreen
import andres.dev.musicnative.ui.screens.MusicScreenYoutube
import andres.dev.musicnative.ui.screens.PlayerScreenYoutube
import andres.dev.musicnative.ui.screens.PlayerScreenYoutubeLoading
import andres.dev.musicnative.ui.screens.SettingsScreen
import andres.dev.musicnative.ui.theme.MusicNativeTheme
import andres.dev.musicnative.ui.viewmodels.*
import andres.dev.musicnative.utils.ThemePreferences
import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.navigation.NavType
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import androidx.navigation.navArgument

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

            // Verificamos si hay sesión guardada apenas inicie Compose
            // ViewModels
            val authViewModel: AuthViewModel by viewModels()
            val remotePlayerViewModel: RemotePlayerViewModel by viewModels()

            LaunchedEffect(Unit) { authViewModel.checkLoginStatus(this@MainActivity) }

            MusicNativeTheme(themeState = themeState) {
                Surface(
                        modifier = Modifier.fillMaxSize(),
                        color = MaterialTheme.colorScheme.background
                ) {
                    NavHost(navController = navController, startDestination = "home") {
                        composable("home") {
                            HomeScreen(
                                    navController = navController,
                                    playbackConnection = playbackServiceConnection,
                                    authViewModel = authViewModel
                            )
                        }
                        composable("local_music") {
                            LocalMusicScreen(playbackConnection = playbackServiceConnection)
                        }
                        composable("music") {
                            MusicScreenYoutube(
                                    navController = navController,
                                    playbackConnection = playbackServiceConnection,
                                    authViewModel = authViewModel,
                                    remotePlayerViewModel = remotePlayerViewModel
                            )
                        }
                        composable("settings") {
                            SettingsScreen(
                                    navController = navController,
                                    themeViewModel = themeViewModel,
                                    remotePlayerViewModel = remotePlayerViewModel
                            )
                        }
                        composable("player") {
                            val currentMediaItem by
                                    playbackServiceConnection.currentMediaItem.collectAsState()
                            val isPlaying by playbackServiceConnection.isPlaying.collectAsState()
                            val currentPosition by
                                    playbackServiceConnection.currentPosition.collectAsState()
                            val duration by playbackServiceConnection.duration.collectAsState()

                            if (currentMediaItem == null) {
                                Box(
                                        modifier =
                                                Modifier.fillMaxSize()
                                                        .background(Color(0xFF050511)),
                                        contentAlignment = Alignment.Center
                                ) {
                                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                                        CircularProgressIndicator(color = Color(0xFF00C6FF))
                                        Spacer(modifier = Modifier.height(16.dp))
                                        Text("Cargando...", color = Color.White)
                                    }
                                }
                            } else {
                                PlayerScreen(
                                        mediaItem = currentMediaItem!!,
                                        isPlaying = isPlaying,
                                        currentPosition = currentPosition,
                                        duration = duration,
                                        onPlayPause = {
                                            if (isPlaying) playbackServiceConnection.pause()
                                            else playbackServiceConnection.play()
                                        },
                                        onNext = { playbackServiceConnection.skipToNext() },
                                        onPrevious = { playbackServiceConnection.skipToPrevious() },
                                        onSeek = { playbackServiceConnection.seekTo(it) }
                                )
                            }
                        }
                        composable("player_youtube") {
                            val currentMediaItem by
                                    playbackServiceConnection.currentMediaItem.collectAsState()
                            val isPlaying by playbackServiceConnection.isPlaying.collectAsState()
                            val currentPosition by
                                    playbackServiceConnection.currentPosition.collectAsState()
                            val duration by playbackServiceConnection.duration.collectAsState()

                            if (currentMediaItem == null) {
                                PlayerScreenYoutubeLoading(
                                        onBack = { navController.popBackStack() }
                                )
                            } else {
                                PlayerScreenYoutube(
                                        mediaItem = currentMediaItem!!,
                                        isPlaying = isPlaying,
                                        currentPosition = currentPosition,
                                        duration = duration,
                                        onPlayPause = {
                                            if (isPlaying) playbackServiceConnection.pause()
                                            else playbackServiceConnection.play()
                                        },
                                        onNext = { playbackServiceConnection.skipToNext() },
                                        onPrevious = { playbackServiceConnection.skipToPrevious() },
                                        onSeek = { playbackServiceConnection.seekTo(it) },
                                        onBack = { navController.popBackStack() }
                                )
                            }
                        }
                        composable(
                                route = "playlist_detail/{playlistId}",
                                arguments =
                                        listOf(
                                                navArgument("playlistId") {
                                                    type = NavType.StringType
                                                }
                                        )
                        ) { backStackEntry ->
                            val playlistId = backStackEntry.arguments?.getString("playlistId") ?: ""
                            PlaylistDetailScreen(
                                    navController = navController,
                                    playlistId = playlistId,
                                    playbackConnection = playbackServiceConnection,
                                    remotePlayerViewModel = remotePlayerViewModel
                            )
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
