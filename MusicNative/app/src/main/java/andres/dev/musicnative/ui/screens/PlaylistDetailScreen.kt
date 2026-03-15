package andres.dev.musicnative.ui.screens

import andres.dev.musicnative.service.*
import andres.dev.musicnative.ui.components.SearchResultCard
import andres.dev.musicnative.ui.viewmodels.RemotePlayerViewModel
import android.net.Uri
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.navigation.NavController
import kotlinx.coroutines.launch

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PlaylistDetailScreen(
        navController: NavController,
        playlistId: String,
        playbackConnection: PlaybackServiceConnection,
        remotePlayerViewModel: RemotePlayerViewModel
) {
    val scope = rememberCoroutineScope()
    val scraper = remember { YouTubeScraperService() }
    var videos by remember { mutableStateOf<List<YouTubeVideo>>(emptyList()) }
    var isLoading by remember { mutableStateOf(true) }

    LaunchedEffect(playlistId) {
        isLoading = true
        videos = scraper.obtenerVideosLista(playlistId)
        isLoading = false
    }

    Scaffold(
            containerColor = Color(0xFF050511),
            topBar = {
                TopAppBar(
                        title = { Text("Detalle de Lista", color = Color.White) },
                        navigationIcon = {
                            IconButton(onClick = { navController.popBackStack() }) {
                                Icon(
                                        Icons.AutoMirrored.Filled.ArrowBack,
                                        contentDescription = "Back",
                                        tint = Color.White
                                )
                            }
                        },
                        colors =
                                TopAppBarDefaults.topAppBarColors(
                                        containerColor = Color.Transparent
                                )
                )
            }
    ) { padding ->
        Column(modifier = Modifier.fillMaxSize().padding(padding)) {
            if (isLoading) {
                Box(modifier = Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                    CircularProgressIndicator(color = Color(0xFF00C6FF))
                }
            } else {
                LazyColumn(modifier = Modifier.fillMaxSize()) {
                    item {
                        Column(modifier = Modifier.padding(16.dp)) {
                            Button(
                                    onClick = {
                                        scope.launch {
                                            isLoading = true
                                            // Limpiamos cola actual
                                            playbackConnection.clearPlaylist()

                                            // Añadimos cada canción con su stream real
                                            videos.forEach { video ->
                                                val streamUrl = scraper.obtenerUrlStream(video.id)
                                                val mediaItem =
                                                        MediaItem.Builder()
                                                                .setMediaId(video.id)
                                                                .setUri(Uri.parse(streamUrl))
                                                                .setMediaMetadata(
                                                                        MediaMetadata.Builder()
                                                                                .setTitle(
                                                                                        video.title
                                                                                )
                                                                                .setArtist(
                                                                                        video.author
                                                                                )
                                                                                .setArtworkUri(
                                                                                        Uri.parse(
                                                                                                video.thumbnailUrl
                                                                                        )
                                                                                )
                                                                                .build()
                                                                )
                                                                .build()
                                                playbackConnection.addTrackToPlaylist(mediaItem)
                                                // El ViewModel también debe saber qué se está
                                                // "reproduciendo" para el PC
                                                remotePlayerViewModel.playTrack(video)
                                            }

                                            playbackConnection.play()
                                            isLoading = false
                                            navController.navigate("player_youtube")
                                        }
                                    },
                                    modifier = Modifier.fillMaxWidth(),
                                    colors =
                                            ButtonDefaults.buttonColors(
                                                    containerColor = Color(0xFF00C6FF)
                                            )
                            ) {
                                Icon(Icons.Default.PlayArrow, contentDescription = null)
                                Spacer(modifier = Modifier.width(8.dp))
                                Text("Reproducir Todo", fontWeight = FontWeight.Bold)
                            }
                            Spacer(modifier = Modifier.height(16.dp))
                            Text(
                                    "${videos.size} canciones",
                                    color = Color.White.copy(alpha = 0.5f),
                                    fontSize = 14.sp
                            )
                        }
                    }
                    items(videos) { video ->
                        SearchResultCard(
                                video = video,
                                playbackConnection = playbackConnection,
                                remoteViewModel = remotePlayerViewModel,
                                onPlayClick = { navController.navigate("player") }
                        )
                    }
                }
            }
        }
    }
}
