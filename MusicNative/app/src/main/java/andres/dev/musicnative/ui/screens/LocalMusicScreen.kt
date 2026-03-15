package andres.dev.musicnative.ui.screens

import andres.dev.musicnative.models.AudioTrack
import andres.dev.musicnative.service.PlaybackServiceConnection
import andres.dev.musicnative.ui.viewmodels.MusicViewModel
import andres.dev.musicnative.utils.FormatUtils
import android.Manifest
import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material3.*
import androidx.compose.runtime.*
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
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import coil.compose.AsyncImage
import coil.request.ImageRequest

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun LocalMusicScreen(
        modifier: Modifier = Modifier,
        viewModel: MusicViewModel = viewModel(),
        playbackConnection: PlaybackServiceConnection
) {
    val tracks by viewModel.audioTracks.collectAsState()
    val isLoading by viewModel.isLoading.collectAsState()

    val isPlaying by playbackConnection.isPlaying.collectAsState()
    val currentMediaItem by playbackConnection.currentMediaItem.collectAsState()

    // Variables para la vista a pantalla completa del Player
    var showFullPlayer by remember { mutableStateOf(false) }

    var hasPermission by remember { mutableStateOf(false) }

    val permissionToRequest =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                Manifest.permission.READ_MEDIA_AUDIO
            } else {
                Manifest.permission.READ_EXTERNAL_STORAGE
            }

    val permissionLauncher =
            rememberLauncherForActivityResult(
                    contract = ActivityResultContracts.RequestPermission()
            ) { isGranted ->
                hasPermission = isGranted
                if (isGranted) {
                    viewModel.loadAudioFiles()
                }
            }

    LaunchedEffect(Unit) { permissionLauncher.launch(permissionToRequest) }

    if (showFullPlayer && currentMediaItem != null) {
        val currentPosition by playbackConnection.currentPosition.collectAsState()
        val duration by playbackConnection.duration.collectAsState()

        PlayerScreen(
                mediaItem = currentMediaItem!!,
                isPlaying = isPlaying,
                currentPosition = currentPosition,
                duration = duration,
                onPlayPause = {
                    if (isPlaying) playbackConnection.pause() else playbackConnection.play()
                },
                onNext = { playbackConnection.skipToNext() },
                onPrevious = { playbackConnection.skipToPrevious() },
                onSeek = { pos -> playbackConnection.seekTo(pos) }
        )
    } else {
        Scaffold(
                topBar = {
                    TopAppBar(
                            title = { Text("MusicNative", fontWeight = FontWeight.Bold) },
                            colors =
                                    TopAppBarDefaults.topAppBarColors(
                                            containerColor = MaterialTheme.colorScheme.background,
                                            titleContentColor = MaterialTheme.colorScheme.primary
                                    )
                    )
                },
                modifier = modifier
        ) { paddingValues ->
            Box(modifier = Modifier.fillMaxSize().padding(paddingValues)) {
                if (!hasPermission) {
                    Column(
                            modifier = Modifier.align(Alignment.Center),
                            horizontalAlignment = Alignment.CenterHorizontally
                    ) {
                        Text("Necesitamos permisos para leer tu música")
                        Spacer(modifier = Modifier.height(16.dp))
                        Button(onClick = { permissionLauncher.launch(permissionToRequest) }) {
                            Text("Otorgar Permiso")
                        }
                    }
                } else if (isLoading) {
                    CircularProgressIndicator(modifier = Modifier.align(Alignment.Center))
                } else if (tracks.isEmpty()) {
                    Text(
                            text = "No se encontraron canciones",
                            modifier = Modifier.align(Alignment.Center)
                    )
                } else {
                    LazyColumn(
                            modifier = Modifier.fillMaxSize(),
                            contentPadding =
                                    PaddingValues(bottom = 100.dp) // Espacio para el mini-player
                    ) {
                        itemsIndexed(tracks) { index, track ->
                            val isSelected = currentMediaItem?.mediaId == track.id.toString()
                            TrackItem(
                                    track = track,
                                    isSelected = isSelected,
                                    onClick = {
                                        val mediaItems = tracks.map { buildMediaItem(it) }
                                        playbackConnection.playAudioTracks(mediaItems, index)
                                    }
                            )
                        }
                    }

                    // Mini Player
                    if (currentMediaItem != null) {
                        MiniPlayer(
                                mediaItem = currentMediaItem!!,
                                isPlaying = isPlaying,
                                onPlayPause = {
                                    if (isPlaying) playbackConnection.pause()
                                    else playbackConnection.play()
                                },
                                onClick = { showFullPlayer = true },
                                modifier = Modifier.align(Alignment.BottomCenter).padding(16.dp)
                        )
                    }
                }
            }
        }
    }
}

fun buildMediaItem(track: AudioTrack): MediaItem {
    return MediaItem.Builder()
            .setMediaId(track.id.toString())
            .setUri(track.uri)
            .setMediaMetadata(
                    MediaMetadata.Builder()
                            .setTitle(track.title)
                            .setArtist(track.artist)
                            .setAlbumTitle(track.album)
                            .setArtworkUri(track.albumArtUri)
                            .build()
            )
            .build()
}

@Composable
fun MiniPlayer(
        mediaItem: MediaItem,
        isPlaying: Boolean,
        onPlayPause: () -> Unit,
        onClick: () -> Unit,
        modifier: Modifier = Modifier
) {
    Card(
            modifier = modifier.fillMaxWidth().height(72.dp).clickable { onClick() },
            shape = RoundedCornerShape(12.dp),
            colors =
                    CardDefaults.cardColors(
                            containerColor = MaterialTheme.colorScheme.primaryContainer
                    )
    ) {
        Row(
                modifier = Modifier.fillMaxSize().padding(horizontal = 12.dp),
                verticalAlignment = Alignment.CenterVertically
        ) {
            AsyncImage(
                    model =
                            ImageRequest.Builder(LocalContext.current)
                                    .data(mediaItem.mediaMetadata.artworkUri)
                                    .crossfade(true)
                                    .build(),
                    contentDescription = "Cover Art",
                    contentScale = ContentScale.Crop,
                    modifier = Modifier.size(48.dp).clip(RoundedCornerShape(8.dp))
            )

            Spacer(modifier = Modifier.width(12.dp))

            Column(modifier = Modifier.weight(1f)) {
                Text(
                        text = mediaItem.mediaMetadata.title?.toString() ?: "Unknown",
                        fontSize = 16.sp,
                        fontWeight = FontWeight.Bold,
                        color = MaterialTheme.colorScheme.onPrimaryContainer,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                )
                Text(
                        text = mediaItem.mediaMetadata.artist?.toString() ?: "Unknown",
                        fontSize = 14.sp,
                        color = MaterialTheme.colorScheme.onPrimaryContainer.copy(alpha = 0.7f),
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                )
            }

            IconButton(onClick = onPlayPause) {
                Icon(
                        imageVector =
                                if (isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                        contentDescription = "Play/Pause",
                        tint = MaterialTheme.colorScheme.onPrimaryContainer,
                        modifier = Modifier.size(32.dp)
                )
            }
        }
    }
}

@Composable
fun TrackItem(track: AudioTrack, isSelected: Boolean, onClick: () -> Unit) {
    Row(
            modifier =
                    Modifier.fillMaxWidth()
                            .clickable { onClick() }
                            .background(
                                    if (isSelected)
                                            MaterialTheme.colorScheme.primaryContainer.copy(
                                                    alpha = 0.3f
                                            )
                                    else Color.Transparent
                            )
                            .padding(horizontal = 16.dp, vertical = 10.dp),
            verticalAlignment = Alignment.CenterVertically
    ) {
        // Cover Art
        Box(
                modifier =
                        Modifier.size(56.dp)
                                .clip(RoundedCornerShape(8.dp))
                                .background(MaterialTheme.colorScheme.surfaceVariant),
                contentAlignment = Alignment.Center
        ) {
            AsyncImage(
                    model =
                            ImageRequest.Builder(LocalContext.current)
                                    .data(track.albumArtUri)
                                    .crossfade(true)
                                    .build(),
                    contentDescription = "Cover Art",
                    contentScale = ContentScale.Crop,
                    modifier = Modifier.fillMaxSize()
            )
        }

        Spacer(modifier = Modifier.width(16.dp))

        // Info
        Column(modifier = Modifier.weight(1f)) {
            Text(
                    text = track.title,
                    fontSize = 16.sp,
                    fontWeight = if (isSelected) FontWeight.Bold else FontWeight.Normal,
                    color =
                            if (isSelected) MaterialTheme.colorScheme.primary
                            else MaterialTheme.colorScheme.onBackground,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
            )
            Spacer(modifier = Modifier.height(4.dp))
            Text(
                    text = "${track.artist} • ${FormatUtils.formatDuration(track.duration)}",
                    fontSize = 14.sp,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
            )
        }
    }
}
