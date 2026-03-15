package andres.dev.musicnative.ui.screens

import android.content.Intent
import android.net.Uri
import andres.dev.musicnative.utils.FormatUtils
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.PlayCircle
import androidx.compose.material.icons.rounded.SkipNext
import androidx.compose.material.icons.rounded.SkipPrevious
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
import androidx.media3.common.MediaItem
import coil.compose.AsyncImage
import coil.request.ImageRequest

@Composable
fun PlayerScreenYoutube(
        mediaItem: MediaItem,
        isPlaying: Boolean,
        currentPosition: Long,
        duration: Long,
        onPlayPause: () -> Unit,
        onNext: () -> Unit,
        onPrevious: () -> Unit,
        onSeek: (Long) -> Unit,
        onBack: () -> Unit,
        modifier: Modifier = Modifier
) {
        val context = LocalContext.current
        
        val videoId = mediaItem.mediaId
        val videoTitle = mediaItem.mediaMetadata.title?.toString() ?: "YouTube"
        val videoArtist = mediaItem.mediaMetadata.artist?.toString() ?: ""
        
        val sliderValue = if (duration > 0) currentPosition.toFloat() / duration.toFloat() else 0f

        Box(modifier = modifier.fillMaxSize().background(Color.Black)) {
                // Fondo con thumbnail del video
                AsyncImage(
                        model = mediaItem.mediaMetadata.artworkUri,
                        contentDescription = "Background",
                        contentScale = androidx.compose.ui.layout.ContentScale.Crop,
                        modifier = Modifier.fillMaxSize()
                )

                // Gradiente overlay
                Box(
                        modifier = Modifier.fillMaxSize().background(
                                androidx.compose.ui.graphics.Brush.verticalGradient(
                                        colors = listOf(
                                                Color.Transparent,
                                                Color.Transparent,
                                                Color(0xCC050511),
                                                Color(0xFF050511)
                                        )
                                )
                        )
                )

                Column(
                        modifier = Modifier.fillMaxSize().padding(horizontal = 24.dp, vertical = 32.dp)
                ) {
                        // Botón back
                        Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.Start
                        ) {
                                IconButton(onClick = onBack) {
                                        Icon(
                                                imageVector = Icons.AutoMirrored.Filled.ArrowBack,
                                                contentDescription = "Volver",
                                                tint = Color.White,
                                                modifier = Modifier.size(28.dp)
                                        )
                                }
                        }

                        Spacer(modifier = Modifier.weight(1f))

                        // Info canción
                        Column {
                                Text(
                                        text = videoTitle,
                                        fontSize = 28.sp,
                                        fontWeight = FontWeight.ExtraBold,
                                        color = Color.White,
                                        maxLines = 2,
                                        overflow = TextOverflow.Ellipsis
                                )
                                Spacer(modifier = Modifier.height(6.dp))
                                Text(
                                        text = videoArtist,
                                        fontSize = 18.sp,
                                        color = Color.White.copy(alpha = 0.7f),
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis
                                )
                        }

                        Spacer(modifier = Modifier.height(16.dp))

                        // Botón para abrir en YouTube
                        Button(
                                onClick = {
                                        val intent = Intent(Intent.ACTION_VIEW, Uri.parse("vnd.youtube:$videoId"))
                                        try {
                                                context.startActivity(intent)
                                        } catch (e: Exception) {
                                                val webIntent = Intent(Intent.ACTION_VIEW, Uri.parse("https://www.youtube.com/watch?v=$videoId"))
                                                context.startActivity(webIntent)
                                        }
                                },
                                modifier = Modifier.fillMaxWidth().height(56.dp),
                                colors = ButtonDefaults.buttonColors(
                                        containerColor = Color.Red
                                )
                        ) {
                                Icon(
                                        imageVector = Icons.Rounded.PlayCircle,
                                        contentDescription = null,
                                        modifier = Modifier.size(24.dp)
                                )
                                Spacer(modifier = Modifier.width(8.dp))
                                Text(
                                        text = "Abrir en YouTube",
                                        fontSize = 16.sp,
                                        fontWeight = FontWeight.Bold
                                )
                        }

                        Spacer(modifier = Modifier.height(24.dp))

                        // Barra progreso
                        ProgressSectionYoutube(
                                currentPosition = currentPosition,
                                duration = duration,
                                sliderValue = sliderValue,
                                onSeek = onSeek
                        )

                        Spacer(modifier = Modifier.height(24.dp))

                        // Controles
                        Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceEvenly,
                                verticalAlignment = Alignment.CenterVertically
                        ) {
                                IconButton(onClick = onPrevious, modifier = Modifier.size(64.dp)) {
                                        Icon(
                                                imageVector = Icons.Rounded.SkipPrevious,
                                                contentDescription = "Anterior",
                                                tint = Color.White,
                                                modifier = Modifier.size(42.dp)
                                        )
                                }

                                Box(
                                        modifier = Modifier.size(80.dp)
                                                .clip(CircleShape)
                                                .background(Color.White)
                                                .clickable { onPlayPause() },
                                        contentAlignment = Alignment.Center
                                ) {
                                        Icon(
                                                imageVector = if (isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                                                contentDescription = "Play/Pause",
                                                tint = Color.Black,
                                                modifier = Modifier.size(42.dp)
                                        )
                                }

                                IconButton(onClick = onNext, modifier = Modifier.size(64.dp)) {
                                        Icon(
                                                imageVector = Icons.Rounded.SkipNext,
                                                contentDescription = "Siguiente",
                                                tint = Color.White,
                                                modifier = Modifier.size(42.dp)
                                        )
                                }
                        }

                        Spacer(modifier = Modifier.height(16.dp))
                }
        }
}

@Composable
fun PlayerScreenYoutubeLoading(
        onBack: () -> Unit,
        modifier: Modifier = Modifier
) {
        Box(modifier = modifier.fillMaxSize().background(Color(0xFF050511))) {
                Column(
                        modifier = Modifier.fillMaxSize().padding(24.dp),
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.Center
                ) {
                        Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.Start
                        ) {
                                IconButton(onClick = onBack) {
                                        Icon(
                                                imageVector = Icons.AutoMirrored.Filled.ArrowBack,
                                                contentDescription = "Volver",
                                                tint = Color.White,
                                                modifier = Modifier.size(28.dp)
                                        )
                                }
                        }

                        Spacer(modifier = Modifier.weight(1f))

                        CircularProgressIndicator(
                                color = Color(0xFF00C6FF),
                                modifier = Modifier.size(64.dp)
                        )

                        Spacer(modifier = Modifier.height(24.dp))

                        Text(
                                text = "Preparando reproductor...",
                                color = Color.White,
                                fontSize = 18.sp,
                                fontWeight = FontWeight.Medium
                        )

                        Spacer(modifier = Modifier.weight(1f))
                }
        }
}

@Composable
fun ProgressSectionYoutube(
        currentPosition: Long,
        duration: Long,
        sliderValue: Float,
        onSeek: (Long) -> Unit
) {
        Column(modifier = Modifier.fillMaxWidth()) {
                Slider(
                        value = sliderValue.coerceIn(0f, 1f),
                        onValueChange = { newValue -> onSeek((newValue * duration).toLong()) },
                        colors = SliderDefaults.colors(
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
                                text = FormatUtils.formatDuration(if (duration < 0) 0 else duration),
                                color = Color.White.copy(alpha = 0.7f),
                                fontSize = 13.sp,
                                fontWeight = FontWeight.Medium
                        )
                }
        }
}
