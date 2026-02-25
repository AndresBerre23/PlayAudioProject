package andres.dev.musicnative.ui.screens

import andres.dev.musicnative.service.PlaybackServiceConnection
import andres.dev.musicnative.ui.viewmodels.AuthViewModel
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.rounded.Folder
import androidx.compose.material.icons.rounded.LibraryMusic
import androidx.compose.material.icons.rounded.PersonOutline
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.navigation.NavController
import coil.compose.AsyncImage

@Composable
fun HomeScreen(
        navController: NavController,
        playbackConnection: PlaybackServiceConnection,
        authViewModel: AuthViewModel = viewModel()
) {
        val context = LocalContext.current
        val isLoggedIn by authViewModel.isLoggedIn.collectAsState()
        val userAvatar by authViewModel.userAvatar.collectAsState()

        // Gradiente dinámico de fondo premium (Dark Neón)
        val bgGradient =
                Brush.verticalGradient(
                        colors = listOf(Color(0xFF0D0D19), Color(0xFF16162C), Color(0xFF0F0F1A))
                )

        Box(modifier = Modifier.fillMaxSize().background(bgGradient)) {
                // Círculos de luz trasera (Orbs)
                Box(
                        modifier =
                                Modifier.offset(x = (-100).dp, y = (-50).dp)
                                        .size(300.dp)
                                        .background(
                                                Brush.radialGradient(
                                                        listOf(
                                                                Color(0xFF00C6FF)
                                                                        .copy(alpha = 0.15f),
                                                                Color.Transparent
                                                        )
                                                )
                                        )
                )
                Box(
                        modifier =
                                Modifier.offset(x = 180.dp, y = 300.dp)
                                        .size(350.dp)
                                        .background(
                                                Brush.radialGradient(
                                                        listOf(
                                                                Color(0xFFFF004D)
                                                                        .copy(alpha = 0.10f),
                                                                Color.Transparent
                                                        )
                                                )
                                        )
                )

                Column(modifier = Modifier.fillMaxSize()) {
                        // Header
                        Row(
                                modifier =
                                        Modifier.fillMaxWidth()
                                                .padding(horizontal = 24.dp, vertical = 24.dp)
                                                .statusBarsPadding(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                        ) {
                                // Configuraciones
                                IconButton(onClick = { navController.navigate("settings") }) {
                                        Icon(
                                                imageVector = Icons.Rounded.Settings,
                                                contentDescription = "Configuración",
                                                tint = Color.White.copy(alpha = 0.8f),
                                                modifier = Modifier.size(28.dp)
                                        )
                                }

                                // Titulo central (simulando neón orbitron)
                                Text(
                                        text = "PlAud7",
                                        color = Color.White,
                                        fontSize = 28.sp,
                                        fontWeight = FontWeight.ExtraBold,
                                        letterSpacing = 2.sp,
                                        style =
                                                androidx.compose.ui.text.TextStyle(
                                                        shadow =
                                                                androidx.compose.ui.graphics.Shadow(
                                                                        color = Color(0xFF00C6FF),
                                                                        blurRadius = 20f
                                                                )
                                                )
                                )

                                // Login Avatar
                                Box(
                                        modifier =
                                                Modifier.size(44.dp)
                                                        .clip(CircleShape)
                                                        .background(Color.White.copy(alpha = 0.1f))
                                                        .clickable {
                                                                if (!isLoggedIn) {
                                                                        authViewModel
                                                                                .signInWithGoogle(
                                                                                        context
                                                                                ) {
                                                                                        android.widget
                                                                                                .Toast
                                                                                                .makeText(
                                                                                                        context,
                                                                                                        "Error en Login: Revisa tu Client ID WEB de Google",
                                                                                                        android.widget
                                                                                                                .Toast
                                                                                                                .LENGTH_LONG
                                                                                                )
                                                                                                .show()
                                                                                }
                                                                }
                                                        },
                                        contentAlignment = Alignment.Center
                                ) {
                                        if (isLoggedIn && userAvatar != null) {
                                                AsyncImage(
                                                        model = userAvatar,
                                                        contentDescription = "Avatar",
                                                        contentScale = ContentScale.Crop,
                                                        modifier = Modifier.fillMaxSize()
                                                )
                                        } else {
                                                Icon(
                                                        imageVector = Icons.Rounded.PersonOutline,
                                                        contentDescription = "Login",
                                                        tint = Color.White.copy(alpha = 0.8f)
                                                )
                                        }
                                }
                        }

                        Spacer(modifier = Modifier.weight(1f))

                        // Textos de Bienvenida
                        Column(modifier = Modifier.fillMaxWidth().padding(horizontal = 24.dp)) {
                                Text(
                                        "Bienvenido,",
                                        color = Color.White.copy(alpha = 0.6f),
                                        fontSize = 16.sp
                                )
                                Text(
                                        "¿Qué vas a escuchar hoy?",
                                        color = Color.White,
                                        fontSize = 26.sp,
                                        fontWeight = FontWeight.Bold,
                                        modifier = Modifier.padding(top = 4.dp, bottom = 40.dp)
                                )
                        }

                        // Options (Cards estilo cristal)
                        Column(
                                modifier = Modifier.fillMaxWidth().padding(horizontal = 24.dp),
                                verticalArrangement = Arrangement.spacedBy(20.dp)
                        ) {
                                // Local Music Card
                                InteractiveMenuCard(
                                        title = "Música Local",
                                        subtitle = "Archivos de este dispositivo",
                                        icon = Icons.Rounded.Folder,
                                        gradientColors =
                                                listOf(Color(0xFF00C6FF), Color(0xFF0072FF)),
                                        onClick = { navController.navigate("local_music") }
                                )

                                // YouTube Music Card
                                InteractiveMenuCard(
                                        title = "YouTube Music",
                                        subtitle =
                                                if (isLoggedIn) "Catálogo online listo"
                                                else "Click para iniciar sesión",
                                        icon = Icons.Rounded.LibraryMusic,
                                        gradientColors =
                                                listOf(Color(0xFFFF004D), Color(0xFF91002A)),
                                        onClick = {
                                                if (isLoggedIn) {
                                                        // TODO: Navegar a pantalla Youtube API
                                                } else {
                                                        authViewModel.signInWithGoogle(context) {
                                                                android.widget.Toast.makeText(
                                                                                context,
                                                                                "Error en Login: Revisa tu Client ID WEB de Google",
                                                                                android.widget.Toast
                                                                                        .LENGTH_LONG
                                                                        )
                                                                        .show()
                                                        }
                                                }
                                        }
                                )
                        }

                        Spacer(modifier = Modifier.weight(1f))
                        Spacer(modifier = Modifier.height(30.dp))
                }
        }
}

@Composable
fun InteractiveMenuCard(
        title: String,
        subtitle: String,
        icon: androidx.compose.ui.graphics.vector.ImageVector,
        gradientColors: List<Color>,
        onClick: () -> Unit
) {
        val interactionSource = remember {
                androidx.compose.foundation.interaction.MutableInteractionSource()
        }
        val isPressed by interactionSource.collectIsPressedAsState()
        val scale by animateFloatAsState(if (isPressed) 0.95f else 1f, label = "ScaleAnimation")

        Card(
                modifier =
                        Modifier.fillMaxWidth()
                                .height(110.dp)
                                .scale(scale)
                                .clickable(
                                        interactionSource = interactionSource,
                                        indication = null,
                                        onClick = onClick
                                ),
                shape = RoundedCornerShape(24.dp),
                colors = CardDefaults.cardColors(containerColor = Color.Transparent),
                elevation = CardDefaults.cardElevation(defaultElevation = 15.dp)
        ) {
                Box(
                        modifier =
                                Modifier.fillMaxSize()
                                        // Una capa oscura suave primero, y encima el gradiente con
                                        // alfa.
                                        // (Glassmorphism + Neón)
                                        .background(
                                                Brush.horizontalGradient(
                                                        gradientColors.map {
                                                                it.copy(alpha = 0.85f)
                                                        }
                                                )
                                        )
                                        .padding(24.dp)
                ) {
                        Row(
                                modifier = Modifier.fillMaxSize(),
                                verticalAlignment = Alignment.CenterVertically
                        ) {
                                // Glow y Container del Icon
                                Box(
                                        modifier =
                                                Modifier.size(56.dp)
                                                        .clip(CircleShape)
                                                        .background(Color.White.copy(alpha = 0.2f)),
                                        contentAlignment = Alignment.Center
                                ) {
                                        Icon(
                                                imageVector = icon,
                                                contentDescription = null,
                                                tint = Color.White,
                                                modifier = Modifier.size(32.dp)
                                        )
                                }

                                Spacer(modifier = Modifier.width(20.dp))

                                Column(modifier = Modifier.weight(1f)) {
                                        Text(
                                                text = title,
                                                color = Color.White,
                                                fontSize = 22.sp,
                                                fontWeight = FontWeight.Bold
                                        )
                                        Spacer(modifier = Modifier.height(2.dp))
                                        Text(
                                                text = subtitle,
                                                color = Color.White.copy(alpha = 0.7f),
                                                fontSize = 14.sp
                                        )
                                }

                                // Flecha de acción
                                Icon(
                                        imageVector = Icons.Filled.PlayArrow,
                                        contentDescription = null,
                                        tint = Color.White.copy(alpha = 0.5f),
                                        modifier = Modifier.size(24.dp)
                                )
                        }
                }
        }
}
