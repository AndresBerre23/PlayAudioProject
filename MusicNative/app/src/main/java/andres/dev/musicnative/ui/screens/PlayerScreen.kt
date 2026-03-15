package andres.dev.musicnative.ui.screens

import andres.dev.musicnative.utils.FormatUtils
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.SkipNext
import androidx.compose.material.icons.rounded.SkipPrevious
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.media3.common.MediaItem
import coil.compose.AsyncImage
import coil.request.ImageRequest

@Composable
fun PlayerScreen(
        mediaItem: MediaItem,
        isPlaying: Boolean,
        currentPosition: Long,
        duration: Long,
        onPlayPause: () -> Unit,
        onNext: () -> Unit,
        onPrevious: () -> Unit,
        onSeek: (Long) -> Unit,
        modifier: Modifier = Modifier
) {
        val sliderValue = if (duration > 0) currentPosition.toFloat() / duration.toFloat() else 0f

        // contenedor principal
        Box(modifier = modifier.fillMaxSize().background(Color.Black)) {
                // fondo cover art
                FullScreenCoverArt(mediaItem = mediaItem)

                // gradiente sombra inferior
                Box(
                        modifier =
                                Modifier.fillMaxSize()
                                        .background(
                                                Brush.verticalGradient(
                                                        colors =
                                                                listOf(
                                                                        Color.Transparent,
                                                                        Color.Transparent,
                                                                        Color(0xCC050511),
                                                                        Color(0xFF050511)
                                                                )
                                                )
                                        )
                )

                // controles y textos
                Column(
                        modifier =
                                Modifier.fillMaxSize()
                                        .padding(horizontal = 24.dp, vertical = 32.dp),
                        horizontalAlignment = Alignment.Start
                ) {
                        // espacio superior
                        Spacer(modifier = Modifier.weight(1f))

                        // info cancion
                        SongInfoSection(mediaItem = mediaItem)

                        Spacer(modifier = Modifier.height(24.dp))

                        // barra progreso
                        ProgressSection(
                                currentPosition = currentPosition,
                                duration = duration,
                                sliderValue = sliderValue,
                                onSeek = onSeek
                        )

                        Spacer(modifier = Modifier.height(24.dp))

                        // controles reproduccion
                        ControlsSection(
                                isPlaying = isPlaying,
                                onPlayPause = onPlayPause,
                                onNext = onNext,
                                onPrevious = onPrevious
                        )

                        Spacer(modifier = Modifier.height(16.dp))
                }
        }
}

@Composable
fun FullScreenCoverArt(mediaItem: MediaItem) {
        AsyncImage(
                model =
                        ImageRequest.Builder(LocalContext.current)
                                .data(mediaItem.mediaMetadata.artworkUri)
                                .crossfade(true)
                                .build(),
                contentDescription = "Background Cover Art",
                contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize()
        )
}

@Composable
fun SongInfoSection(mediaItem: MediaItem) {
        Column(modifier = Modifier.fillMaxWidth(), horizontalAlignment = Alignment.Start) {
                Text(
                        text = mediaItem.mediaMetadata.title?.toString() ?: "Desconocido",
                        fontSize = 32.sp,
                        fontWeight = FontWeight.ExtraBold,
                        color = Color.White,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                )
                Spacer(modifier = Modifier.height(6.dp))
                Text(
                        text = mediaItem.mediaMetadata.artist?.toString() ?: "Artista Desconocido",
                        fontSize = 18.sp,
                        color = Color.White.copy(alpha = 0.7f),
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                )
        }
}

@Composable
fun ProgressSection(
        currentPosition: Long,
        duration: Long,
        sliderValue: Float,
        onSeek: (Long) -> Unit
) {
        Column(modifier = Modifier.fillMaxWidth()) {
                Slider(
                        value = sliderValue.coerceIn(0f, 1f),
                        onValueChange = { newValue -> onSeek((newValue * duration).toLong()) },
                        colors =
                                SliderDefaults.colors(
                                        thumbColor = Color.White,
                                        activeTrackColor = Color.White,
                                        inactiveTrackColor = Color.White.copy(alpha = 0.2f)
                                ),
                        modifier = Modifier.fillMaxWidth()
                )

                Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween
                ) {
                        Text(
                                text = FormatUtils.formatDuration(currentPosition),
                                color = Color.White.copy(alpha = 0.7f),
                                fontSize = 13.sp,
                                fontWeight = FontWeight.Medium
                        )
                        Text(
                                text =
                                        FormatUtils.formatDuration(
                                                if (duration < 0) 0 else duration
                                        ),
                                color = Color.White.copy(alpha = 0.7f),
                                fontSize = 13.sp,
                                fontWeight = FontWeight.Medium
                        )
                }
        }
}

@Composable
fun ControlsSection(
        isPlaying: Boolean,
        onPlayPause: () -> Unit,
        onNext: () -> Unit,
        onPrevious: () -> Unit
) {
        Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceEvenly,
                verticalAlignment = Alignment.CenterVertically
        ) {
                // boton anterior
                IconButton(onClick = onPrevious, modifier = Modifier.size(64.dp)) {
                        Icon(
                                imageVector = Icons.Rounded.SkipPrevious,
                                contentDescription = "Anterior",
                                tint = Color.White,
                                modifier = Modifier.size(42.dp)
                        )
                }

                // boton play pause
                Box(
                        modifier =
                                Modifier.size(80.dp)
                                        .clip(CircleShape)
                                        .background(Color.White)
                                        .clickable { onPlayPause() },
                        contentAlignment = Alignment.Center
                ) {
                        Icon(
                                imageVector =
                                        if (isPlaying) Icons.Rounded.Pause
                                        else Icons.Rounded.PlayArrow,
                                contentDescription = "Play/Pause",
                                tint = Color.Black,
                                modifier = Modifier.size(42.dp)
                        )
                }

                // boton siguiente
                IconButton(onClick = onNext, modifier = Modifier.size(64.dp)) {
                        Icon(
                                imageVector = Icons.Rounded.SkipNext,
                                contentDescription = "Siguiente",
                                tint = Color.White,
                                modifier = Modifier.size(42.dp)
                        )
                }
        }
}
