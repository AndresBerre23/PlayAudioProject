package andres.dev.musicnative.ui.screens

import andres.dev.musicnative.service.PlaybackServiceConnection
import andres.dev.musicnative.service.YouTubePlaylist
import andres.dev.musicnative.service.YouTubeScraperService
import andres.dev.musicnative.service.YouTubeVideo
import andres.dev.musicnative.ui.components.*
import andres.dev.musicnative.ui.viewmodels.AuthViewModel
import andres.dev.musicnative.ui.viewmodels.RemotePlayerViewModel
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.TrendingUp
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.History
import androidx.compose.material.icons.rounded.LibraryMusic
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.navigation.NavController
import kotlinx.coroutines.delay

@Composable
fun MusicScreen(
        navController: NavController,
        playbackConnection: PlaybackServiceConnection,
        authViewModel: AuthViewModel,
        remotePlayerViewModel: RemotePlayerViewModel = viewModel()
) {
        val scraper = remember { YouTubeScraperService() }
        var searchQuery by remember { mutableStateOf("") }
        var searchResults by remember { mutableStateOf<List<YouTubeVideo>>(emptyList()) }
        var playlistResults by remember { mutableStateOf<List<YouTubePlaylist>>(emptyList()) }
        var isSearching by remember { mutableStateOf(false) }

        // Estados del Algoritmo Real
        val recentTracks by remotePlayerViewModel.recentTracks.collectAsState(initial = emptyList())
        val trackCounts by remotePlayerViewModel.trackCounts.collectAsState(initial = emptyMap())

        // Videos y Playlists recomendados por defecto
        var recommendedVideos by remember { mutableStateOf<List<YouTubeVideo>>(emptyList()) }
        var recommendedPlaylists by remember { mutableStateOf<List<YouTubePlaylist>>(emptyList()) }
        var isLoadingHome by remember { mutableStateOf(false) }

        val isLoggedIn by authViewModel.isLoggedIn.collectAsState()
        val userAvatar by authViewModel.userAvatar.collectAsState()

        // Carga inicial
        LaunchedEffect(Unit) {
                isLoadingHome = true
                val (videos, playlists) = scraper.buscar("Top Hits 2024")
                recommendedVideos = videos
                recommendedPlaylists = playlists
                isLoadingHome = false
        }

        // Búsqueda con Debounce (500ms)
        LaunchedEffect(searchQuery) {
                if (searchQuery.isNotBlank()) {
                        isSearching = true
                        delay(500)
                        val (videos, playlists) = scraper.buscar(searchQuery)
                        searchResults = videos
                        playlistResults = playlists
                        isSearching = false
                } else {
                        searchResults = emptyList()
                        playlistResults = emptyList()
                        isSearching = false
                }
        }

        Scaffold(
                modifier = Modifier.fillMaxSize(),
                containerColor = Color(0xFF050511),
                topBar = {
                        MusicTopBar(
                                onBack = { navController.popBackStack() },
                                userAvatar = userAvatar,
                                isLoggedIn = isLoggedIn,
                                onProfileClick = {
                                        // TODO: Implementar diálogo de logout si se requiere aquí
                                }
                        )
                }
        ) { padding ->
                Column(
                        modifier =
                                Modifier.fillMaxSize()
                                        .padding(padding)
                                        .background(Color(0xFF050511))
                ) {
                        SearchSection(
                                query = searchQuery,
                                onQueryChange = { searchQuery = it },
                                isSearching = isSearching
                        )

                        LazyColumn(modifier = Modifier.weight(1f)) {
                                if (searchQuery.isEmpty()) {
                                        // MÁS ESCUCHADAS (Ordenadas por frecuencia real)
                                        val topVideos =
                                                recentTracks
                                                        .sortedByDescending {
                                                                trackCounts[it.id] ?: 0
                                                        }
                                                        .take(10)

                                        if (topVideos.isNotEmpty()) {
                                                item {
                                                        SectionHeader(
                                                                "Más escuchadas",
                                                                Icons.AutoMirrored.Rounded
                                                                        .TrendingUp
                                                        )
                                                }
                                                item {
                                                        HorizontalVideoList(
                                                                topVideos,
                                                                playbackConnection,
                                                                remotePlayerViewModel
                                                        ) { navController.navigate("player") }
                                                }
                                        }

                                        // SECCIÓN DE PLAYLISTS
                                        if (recommendedPlaylists.isNotEmpty()) {
                                                item {
                                                        SectionHeader(
                                                                "Listas de reproducción",
                                                                Icons.Rounded.LibraryMusic
                                                        )
                                                }
                                                item {
                                                        HorizontalPlaylistList(
                                                                recommendedPlaylists
                                                        ) { playlistId ->
                                                                navController.navigate(
                                                                        "playlist_detail/$playlistId"
                                                                )
                                                        }
                                                }
                                        }

                                        // RECIENTES (Historial real)
                                        if (recentTracks.isNotEmpty()) {
                                                item {
                                                        SectionHeader(
                                                                "Reproducidas recientemente",
                                                                Icons.Rounded.History
                                                        )
                                                }
                                                item {
                                                        HorizontalVideoList(
                                                                recentTracks,
                                                                playbackConnection,
                                                                remotePlayerViewModel
                                                        ) { navController.navigate("player") }
                                                }
                                        }

                                        // RECOMENDACIONES
                                        if (recommendedVideos.isNotEmpty()) {
                                                item {
                                                        SectionHeader(
                                                                "Recomendado para ti",
                                                                Icons.Rounded.Favorite
                                                        )
                                                }
                                                item {
                                                        HorizontalVideoList(
                                                                recommendedVideos,
                                                                playbackConnection,
                                                                remotePlayerViewModel
                                                        ) { navController.navigate("player") }
                                                }
                                        }

                                        if (isLoadingHome) {
                                                item {
                                                        Box(
                                                                Modifier.fillMaxWidth()
                                                                        .height(200.dp),
                                                                contentAlignment = Alignment.Center
                                                        ) {
                                                                CircularProgressIndicator(
                                                                        color = Color(0xFF00C6FF)
                                                                )
                                                        }
                                                }
                                        }
                                } else {
                                        // RESULTADOS DE BÚSQUEDA
                                        if (playlistResults.isNotEmpty()) {
                                                item {
                                                        SectionHeader(
                                                                "Listas de reproducción",
                                                                Icons.Rounded.LibraryMusic
                                                        )
                                                }
                                                item {
                                                        HorizontalPlaylistList(playlistResults) {
                                                                playlistId ->
                                                                navController.navigate(
                                                                        "playlist_detail/$playlistId"
                                                                )
                                                        }
                                                }
                                                item {
                                                        SectionHeader(
                                                                "Canciones",
                                                                Icons.Rounded.LibraryMusic
                                                        )
                                                }
                                        }

                                        items(searchResults) { video ->
                                                SearchResultCard(
                                                        video,
                                                        playbackConnection,
                                                        remotePlayerViewModel
                                                ) { navController.navigate("player") }
                                        }
                                }
                        }
                }
        }
}
