package andres.dev.musicnative.ui.screens

import andres.dev.musicnative.service.PlaybackServiceConnection
import andres.dev.musicnative.ui.viewmodels.AuthViewModel
import android.widget.Toast
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.rounded.Folder
import androidx.compose.material.icons.rounded.LibraryMusic
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.blur
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shadow
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.TextStyle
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
        val scrollState = rememberScrollState()
        var showLogoutDialog by remember { mutableStateOf(false) }

        if (showLogoutDialog) {
                AlertDialog(
                        onDismissRequest = { showLogoutDialog = false },
                        title = { Text("Cerrar Sesión") },
                        text = { Text("¿Estás seguro de que deseas cerrar sesión?") },
                        confirmButton = {
                                TextButton(
                                        onClick = {
                                                authViewModel.signOut(context)
                                                showLogoutDialog = false
                                        }
                                ) { Text("Sí, cerrar sesión") }
                        },
                        dismissButton = {
                                TextButton(onClick = { showLogoutDialog = false }) {
                                        Text("Cancelar")
                                }
                        }
                )
        }

        Box(modifier = Modifier.fillMaxSize().background(Color(0xFF050511))) {
                // fondo con orbs difuminados
                BackgroundGlows()

                Column(
                        modifier =
                                Modifier.fillMaxSize()
                                        .statusBarsPadding()
                                        .verticalScroll(scrollState)
                                        .padding(horizontal = 24.dp)
                ) {
                        // barra superior
                        TopBarSection(
                                onSettingsClick = { navController.navigate("settings") },
                                userAvatar = userAvatar,
                                isLoggedIn = isLoggedIn,
                                onLoginClick = {
                                        if (isLoggedIn) {
                                                showLogoutDialog = true
                                        } else {
                                                authViewModel.signInWithGoogle(context) { errorMsg
                                                        ->
                                                        Toast.makeText(
                                                                        context,
                                                                        "Error Login: $errorMsg",
                                                                        Toast.LENGTH_LONG
                                                                )
                                                                .show()
                                                }
                                        }
                                }
                        )

                        Spacer(modifier = Modifier.height(40.dp))

                        // titulos principales
                        WelcomeSection()

                        Spacer(modifier = Modifier.height(30.dp))

                        // tarjetas de opciones
                        MusicOptionCard(
                                title = "Música Local",
                                subtitle = "Tus archivos MP3",
                                icon = Icons.Rounded.Folder,
                                accentColor = Color(0xFF00C6FF),
                                onClick = { navController.navigate("local_music") }
                        )

                        Spacer(modifier = Modifier.height(16.dp))

                        MusicOptionCard(
                                title = "YouTube Music",
                                subtitle = if (isLoggedIn) "Streaming activo" else "Inicia sesión",
                                icon = Icons.Rounded.LibraryMusic,
                                accentColor = Color(0xFFFF0055),
                                onClick = {
                                        if (isLoggedIn) {
                                                navController.navigate("music")
                                        } else {
                                                authViewModel.signInWithGoogle(context) { errorMsg
                                                        ->
                                                        Toast.makeText(
                                                                        context,
                                                                        "Error Login: $errorMsg",
                                                                        Toast.LENGTH_LONG
                                                                )
                                                                .show()
                                                }
                                        }
                                }
                        )

                        Spacer(modifier = Modifier.height(100.dp))
                }
        }
}

@Composable
fun BackgroundGlows() {
        // dibujo de luces traseras
        Canvas(modifier = Modifier.fillMaxSize().blur(80.dp)) {
                drawCircle(
                        brush =
                                Brush.radialGradient(
                                        colors =
                                                listOf(
                                                        Color(0xFF00C6FF).copy(alpha = 0.2f),
                                                        Color.Transparent
                                                ),
                                        radius = 600f
                                ),
                        center = Offset(0f, 0f),
                        radius = 500f
                )
                drawCircle(
                        brush =
                                Brush.radialGradient(
                                        colors =
                                                listOf(
                                                        Color(0xFFFF0055).copy(alpha = 0.15f),
                                                        Color.Transparent
                                                ),
                                        radius = 700f
                                ),
                        center = Offset(size.width, size.height * 0.6f),
                        radius = 600f
                )
        }
}

@Composable
fun TopBarSection(
        onSettingsClick: () -> Unit,
        userAvatar: String?,
        isLoggedIn: Boolean,
        onLoginClick: () -> Unit
) {
        Row(
                modifier = Modifier.fillMaxWidth().padding(vertical = 20.dp),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
        ) {
                // boton ajustes
                IconButton(
                        onClick = onSettingsClick,
                        modifier =
                                Modifier.size(42.dp)
                                        .background(Color.White.copy(alpha = 0.05f), CircleShape)
                ) {
                        Icon(
                                imageVector = Icons.Rounded.Settings,
                                contentDescription = "Config",
                                tint = Color.White.copy(alpha = 0.7f),
                                modifier = Modifier.size(20.dp)
                        )
                }

                // logo texto neon
                Text(
                        text = "PLAUD7",
                        style =
                                TextStyle(
                                        color = Color.White,
                                        fontSize = 22.sp,
                                        fontWeight = FontWeight.Black,
                                        letterSpacing = 4.sp,
                                        shadow = Shadow(Color(0xFF00C6FF), blurRadius = 25f)
                                )
                )

                // avatar usuario
                Box(
                        modifier =
                                Modifier.size(42.dp)
                                        .clip(CircleShape)
                                        .background(Color.White.copy(alpha = 0.05f))
                                        .clickable { onLoginClick() },
                        contentAlignment = Alignment.Center
                ) {
                        if (isLoggedIn && userAvatar != null) {
                                AsyncImage(
                                        model = userAvatar,
                                        contentDescription = "Profile",
                                        contentScale = ContentScale.Crop,
                                        modifier = Modifier.fillMaxSize()
                                )
                        } else {
                                Icon(
                                        imageVector = Icons.Rounded.Person,
                                        contentDescription = "Login",
                                        tint = Color.White.copy(alpha = 0.7f),
                                        modifier = Modifier.size(20.dp)
                                )
                        }
                }
        }
}

@Composable
fun WelcomeSection() {
        Column {
                Text(
                        text = "Hola de nuevo,",
                        style =
                                TextStyle(
                                        color = Color.White.copy(alpha = 0.6f),
                                        fontSize = 16.sp,
                                        fontWeight = FontWeight.Normal
                                )
                )
                Spacer(modifier = Modifier.height(8.dp))
                Text(
                        text = "¿Qué escuchamos\nhoy?",
                        style =
                                TextStyle(
                                        color = Color.White,
                                        fontSize = 32.sp,
                                        fontWeight = FontWeight.Bold,
                                        lineHeight = 40.sp
                                )
                )
        }
}

@Composable
fun MusicOptionCard(
        title: String,
        subtitle: String,
        icon: ImageVector,
        accentColor: Color,
        onClick: () -> Unit
) {
        Card(
                onClick = onClick,
                modifier = Modifier.fillMaxWidth().height(120.dp),
                shape = RoundedCornerShape(24.dp),
                colors =
                        CardDefaults.cardColors(
                                containerColor = Color(0xFF131320).copy(alpha = 0.6f)
                        ),
                border = BorderStroke(1.dp, Color.White.copy(alpha = 0.08f))
        ) {
                Row(
                        modifier = Modifier.fillMaxSize().padding(24.dp),
                        verticalAlignment = Alignment.CenterVertically
                ) {
                        // icono con fondo glow
                        Box(
                                modifier =
                                        Modifier.size(56.dp)
                                                .background(
                                                        brush =
                                                                Brush.linearGradient(
                                                                        listOf(
                                                                                accentColor.copy(
                                                                                        alpha = 0.2f
                                                                                ),
                                                                                Color.Transparent
                                                                        )
                                                                ),
                                                        shape = CircleShape
                                                )
                                                .border(
                                                        1.dp,
                                                        accentColor.copy(alpha = 0.3f),
                                                        CircleShape
                                                ),
                                contentAlignment = Alignment.Center
                        ) {
                                Icon(
                                        imageVector = icon,
                                        contentDescription = null,
                                        tint = accentColor,
                                        modifier = Modifier.size(26.dp)
                                )
                        }

                        Spacer(modifier = Modifier.width(20.dp))

                        // textos
                        Column(modifier = Modifier.weight(1f)) {
                                Text(
                                        text = title,
                                        color = Color.White,
                                        fontSize = 18.sp,
                                        fontWeight = FontWeight.SemiBold
                                )
                                Text(
                                        text = subtitle,
                                        color = Color.White.copy(alpha = 0.5f),
                                        fontSize = 13.sp
                                )
                        }

                        // flecha
                        Icon(
                                imageVector = Icons.Filled.PlayArrow,
                                contentDescription = null,
                                tint = Color.White.copy(alpha = 0.3f),
                                modifier = Modifier.size(20.dp)
                        )
                }
        }
}
