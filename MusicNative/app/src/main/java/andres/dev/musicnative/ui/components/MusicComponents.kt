package andres.dev.musicnative.ui.components

import andres.dev.musicnative.service.PlaybackServiceConnection
import andres.dev.musicnative.service.YouTubePlaylist
import andres.dev.musicnative.service.YouTubeScraperService
import andres.dev.musicnative.service.YouTubeVideo
import andres.dev.musicnative.ui.viewmodels.RemotePlayerViewModel
import android.content.Context
import android.net.Uri
import android.util.Log
import android.widget.Toast
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.*
import androidx.compose.material.icons.automirrored.rounded.PlaylistPlay
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import coil.compose.AsyncImage
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

@Composable
fun SectionHeader(title: String, icon: androidx.compose.ui.graphics.vector.ImageVector) {
        Row(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 12.dp),
                verticalAlignment = Alignment.CenterVertically
        ) {
                Icon(
                        icon,
                        contentDescription = null,
                        tint = Color(0xFF00C6FF),
                        modifier = Modifier.size(20.dp)
                )
                Spacer(modifier = Modifier.width(8.dp))
                Text(title, color = Color.White, fontSize = 18.sp, fontWeight = FontWeight.Bold)
        }
}

@Composable
fun HorizontalVideoList(
        videos: List<YouTubeVideo>,
        playbackConnection: PlaybackServiceConnection,
        remoteViewModel: RemotePlayerViewModel,
        onPlayClick: () -> Unit
) {
        val scope = rememberCoroutineScope()
        val scraper = remember { YouTubeScraperService() }
        val context = LocalContext.current

        if (videos.isEmpty()) return

        LazyRow(
                contentPadding = PaddingValues(horizontal = 16.dp),
                horizontalArrangement = Arrangement.spacedBy(12.dp)
        ) {
                items(videos) { video ->
                        Column(
                                modifier =
                                        Modifier.width(130.dp).clickable {
                                                scope.launch {
                                                        val success =
                                                                reproducirVideo(
                                                                        video,
                                                                        playbackConnection,
                                                                        remoteViewModel,
                                                                        scraper,
                                                                        context,
                                                                        onPlayClick
                                                                )
                                                        if (!success) {
                                                                Toast.makeText(
                                                                                context,
                                                                                "Error al obtener audio. Intenta otra canción.",
                                                                                Toast.LENGTH_SHORT
                                                                        )
                                                                        .show()
                                                        }
                                                }
                                        }
                        ) {
                                Box(
                                        modifier =
                                                Modifier.size(130.dp)
                                                        .clip(RoundedCornerShape(12.dp))
                                                        .background(Color(0xFF1A1A2E)),
                                        contentAlignment = Alignment.Center
                                ) {
                                        AsyncImage(
                                                model = video.thumbnailUrl,
                                                contentDescription = "Thumbnail",
                                                contentScale = ContentScale.Crop,
                                                modifier = Modifier.fillMaxSize()
                                        )
                                }
                                Spacer(modifier = Modifier.height(8.dp))
                                Text(
                                        video.title,
                                        color = Color.White,
                                        fontWeight = FontWeight.Bold,
                                        fontSize = 14.sp,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis
                                )
                                Text(
                                        video.author,
                                        color = Color.White.copy(alpha = 0.5f),
                                        fontSize = 12.sp,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis
                                )
                        }
                }
        }
}

@Composable
fun HorizontalPlaylistList(playlists: List<YouTubePlaylist>, onPlaylistClick: (String) -> Unit) {
        if (playlists.isEmpty()) return

        LazyRow(
                contentPadding = PaddingValues(horizontal = 16.dp),
                horizontalArrangement = Arrangement.spacedBy(12.dp)
        ) {
                items(playlists.size) { index ->
                        val playlist = playlists[index]
                        PlaylistCard(playlist, onClick = { onPlaylistClick(playlist.id) })
                }
        }
}

@Composable
fun PlaylistCard(playlist: YouTubePlaylist, onClick: () -> Unit) {
        Column(modifier = Modifier.width(150.dp).clickable(onClick = onClick)) {
                Box(
                        modifier =
                                Modifier.size(150.dp)
                                        .clip(RoundedCornerShape(12.dp))
                                        .background(Color(0xFF1A1A2E)),
                        contentAlignment = Alignment.Center
                ) {
                        AsyncImage(
                                model = playlist.thumbnailUrl,
                                contentDescription = "Playlist Thumbnail",
                                contentScale = ContentScale.Crop,
                                modifier = Modifier.fillMaxSize()
                        )
                        // Icono superpuesto para indicar que es una lista de reproducción
                        Box(
                                modifier =
                                        Modifier.fillMaxSize()
                                                .background(Color.Black.copy(alpha = 0.3f)),
                                contentAlignment = Alignment.BottomEnd
                        ) {
                                Row(
                                        modifier =
                                                Modifier.padding(8.dp)
                                                        .background(
                                                                Color.Black.copy(alpha = 0.6f),
                                                                RoundedCornerShape(4.dp)
                                                        )
                                                        .padding(
                                                                horizontal = 6.dp,
                                                                vertical = 2.dp
                                                        ),
                                        verticalAlignment = Alignment.CenterVertically
                                ) {
                                        Icon(
                                                Icons.AutoMirrored.Rounded
                                                        .PlaylistPlay, // <-- ASÍ ES CORRECTO
                                                contentDescription = null,
                                                tint = Color.White,
                                                modifier = Modifier.size(16.dp)
                                        )
                                        Spacer(modifier = Modifier.width(4.dp))
                                        Text(
                                                playlist.videoCount,
                                                color = Color.White,
                                                fontSize = 10.sp,
                                                fontWeight = FontWeight.Bold
                                        )
                                }
                        }
                }
                Spacer(modifier = Modifier.height(8.dp))
                Text(
                        playlist.title,
                        color = Color.White,
                        fontWeight = FontWeight.Bold,
                        fontSize = 14.sp,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                )
                Text(
                        playlist.author,
                        color = Color.White.copy(alpha = 0.5f),
                        fontSize = 12.sp,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                )
        }
}

@Composable
fun SearchResultCard(
        video: YouTubeVideo,
        playbackConnection: PlaybackServiceConnection,
        remoteViewModel: RemotePlayerViewModel,
        onPlayClick: () -> Unit
) {
        val scope = rememberCoroutineScope()
        val scraper = remember { YouTubeScraperService() }
        val context = LocalContext.current

        Row(
                modifier =
                        Modifier.fillMaxWidth()
                                .padding(bottom = 12.dp)
                                .background(
                                        Color.White.copy(alpha = 0.03f),
                                        RoundedCornerShape(12.dp)
                                )
                                .border(
                                        1.dp,
                                        Color.White.copy(alpha = 0.05f),
                                        RoundedCornerShape(12.dp)
                                )
                                .clickable {
                                        scope.launch {
                                                val success =
                                                        reproducirVideo(
                                                                video,
                                                                playbackConnection,
                                                                remoteViewModel,
                                                                scraper,
                                                                context,
                                                                onPlayClick
                                                        )
                                                if (!success) {
                                                        Toast.makeText(
                                                                        context,
                                                                        "Error al obtener audio. Intenta otra canción.",
                                                                        Toast.LENGTH_SHORT
                                                                )
                                                                .show()
                                                }
                                        }
                                }
                                .padding(12.dp),
                verticalAlignment = Alignment.CenterVertically
        ) {
                Box(
                        modifier =
                                Modifier.width(100.dp)
                                        .height(56.dp)
                                        .clip(RoundedCornerShape(8.dp))
                                        .background(Color(0xFF1A1A2E)),
                        contentAlignment = Alignment.Center
                ) {
                        AsyncImage(
                                model = video.thumbnailUrl,
                                contentDescription = "Thumbnail",
                                contentScale = ContentScale.Crop,
                                modifier = Modifier.fillMaxSize()
                        )
                }
                Spacer(modifier = Modifier.width(12.dp))
                Column(modifier = Modifier.weight(1f)) {
                        Text(
                                video.title,
                                color = Color.White,
                                fontWeight = FontWeight.Bold,
                                fontSize = 13.sp,
                                maxLines = 2,
                                overflow = TextOverflow.Ellipsis
                        )
                        Text(video.author, color = Color.White.copy(alpha = 0.5f), fontSize = 12.sp)
                }
                IconButton(
                        onClick = {
                                scope.launch {
                                        val success =
                                                reproducirVideo(
                                                        video,
                                                        playbackConnection,
                                                        remoteViewModel,
                                                        scraper,
                                                        context,
                                                        onPlayClick
                                                )
                                        if (!success) {
                                                Toast.makeText(
                                                                context,
                                                                "Error al obtener audio. Intenta otra canción.",
                                                                Toast.LENGTH_SHORT
                                                        )
                                                        .show()
                                        }
                                }
                        },
                        modifier =
                                Modifier.size(36.dp)
                                        .background(
                                                Color(0xFF00C6FF).copy(alpha = 0.15f),
                                                CircleShape
                                        )
                ) {
                        Icon(
                                Icons.Default.PlayArrow,
                                contentDescription = "Play",
                                tint = Color(0xFF00C6FF),
                                modifier = Modifier.size(20.dp)
                        )
                }
        }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun MusicTopBar(
        onBack: () -> Unit,
        userAvatar: String?,
        isLoggedIn: Boolean,
        onProfileClick: () -> Unit
) {
        TopAppBar(
                title = {
                        Text(
                                "Música Remota",
                                color = Color.White,
                                fontWeight = FontWeight.Bold,
                                fontSize = 18.sp
                        )
                },
                navigationIcon = {
                        IconButton(onClick = onBack) {
                                Icon(
                                        Icons.Default.ArrowBackIosNew,
                                        contentDescription = "Back",
                                        tint = Color.White
                                )
                        }
                },
                actions = {
                        if (isLoggedIn && userAvatar != null) {
                                Box(
                                        modifier =
                                                Modifier.padding(end = 16.dp)
                                                        .size(30.dp)
                                                        .clip(CircleShape)
                                                        .clickable(onClick = onProfileClick)
                                ) {
                                        AsyncImage(
                                                model = userAvatar,
                                                contentDescription = "Profile",
                                                contentScale = ContentScale.Crop,
                                                modifier = Modifier.fillMaxSize()
                                        )
                                }
                        } else {
                                IconButton(onClick = { /* TODO: Login */}) {
                                        Icon(
                                                Icons.Default.PersonOutline,
                                                contentDescription = "Profile",
                                                tint = Color.White.copy(alpha = 0.54f)
                                        )
                                }
                        }
                },
                colors = TopAppBarDefaults.topAppBarColors(containerColor = Color.Transparent)
        )
}

@Composable
fun SearchSection(query: String, onQueryChange: (String) -> Unit, isSearching: Boolean) {
        OutlinedTextField(
                value = query,
                onValueChange = onQueryChange,
                modifier = Modifier.fillMaxWidth().padding(16.dp),
                placeholder = {
                        Text("Buscar en YouTube...", color = Color.White.copy(alpha = 0.5f))
                },
                leadingIcon = {
                        Icon(
                                Icons.Default.Search,
                                contentDescription = null,
                                tint = Color(0xFF00C6FF)
                        )
                },
                trailingIcon = {
                        if (isSearching) {
                                CircularProgressIndicator(
                                        modifier = Modifier.size(20.dp),
                                        color = Color(0xFF00C6FF),
                                        strokeWidth = 2.dp
                                )
                        }
                },
                colors =
                        OutlinedTextFieldDefaults.colors(
                                focusedBorderColor = Color.Transparent,
                                unfocusedBorderColor = Color.Transparent,
                                focusedContainerColor = Color.White.copy(alpha = 0.05f),
                                unfocusedContainerColor = Color.White.copy(alpha = 0.05f),
                                focusedTextColor = Color.White,
                                unfocusedTextColor = Color.White
                        ),
                shape = RoundedCornerShape(15.dp),
                singleLine = true
        )
}

private suspend fun reproducirVideo(
        video: YouTubeVideo,
        playbackConnection: PlaybackServiceConnection,
        remoteViewModel: RemotePlayerViewModel,
        scraper: YouTubeScraperService,
        context: Context,
        onNavigate: () -> Unit
): Boolean {
        Log.d("YouTubeScraper", "playVideo iniciado para videoId: ${video.id}")
        // Notificar al ViewModel remoto inmediatamente (para que el PC reciba la URL de YT rápido)
        remoteViewModel.playTrack(video)

        // Obtener Stream URL para reproducción local (ExoPlayer)
        Log.d("YouTubeScraper", "Llamando a scraper.obtenerUrlStream...")
        val streamUrl = scraper.obtenerUrlStream(video.id)

        if (streamUrl.isEmpty()) {
                Log.e("YouTubeScraper", "streamUrl obtenido está VACÍO. Fallo total de extracción.")
                return false
        }

        Log.d("YouTubeScraper", "Stream obtenido exitosamente, preparando MediaItem...")
        withContext(Dispatchers.Main) {
                val mediaItem =
                        MediaItem.Builder()
                                .setMediaId(video.id)
                                .setUri(Uri.parse(streamUrl))
                                .setMediaMetadata(
                                        MediaMetadata.Builder()
                                                .setTitle(video.title)
                                                .setArtist(video.author)
                                                .setArtworkUri(Uri.parse(video.thumbnailUrl))
                                                .build()
                                )
                                .build()
                playbackConnection.playTrack(mediaItem)
                onNavigate()
        }
        return true
}
