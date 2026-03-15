package andres.dev.musicnative.ui.screens

import andres.dev.musicnative.ui.viewmodels.*
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.ArrowBack
import androidx.compose.material3.*
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.navigation.NavController

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SettingsScreen(
        navController: NavController,
        themeViewModel: ThemeViewModel,
        remotePlayerViewModel: RemotePlayerViewModel = viewModel()
) {
    val themeState by themeViewModel.themeState.collectAsState()
    val pcIp by remotePlayerViewModel.pcIp.collectAsState()
    val isConnected by remotePlayerViewModel.isConnected.collectAsState()
    Scaffold(
            topBar = {
                TopAppBar(
                        title = { Text("Ajustes", color = Color.White) },
                        navigationIcon = {
                            IconButton(onClick = { navController.popBackStack() }) {
                                Icon(
                                        Icons.Rounded.ArrowBack,
                                        contentDescription = "Volver",
                                        tint = Color.White
                                )
                            }
                        },
                        colors =
                                TopAppBarDefaults.topAppBarColors(
                                        containerColor = Color(0xFF0F0F1A)
                                )
                )
            },
            containerColor = Color(0xFF0F0F1A)
    ) { paddingValues ->
        Column(
                modifier =
                        Modifier.fillMaxSize()
                                .padding(paddingValues)
                                .padding(horizontal = 20.dp, vertical = 20.dp)
        ) {
            Text(
                    text = "Apariencia",
                    color = Color(0xFF00C6FF),
                    fontWeight = FontWeight.Bold,
                    style = MaterialTheme.typography.titleMedium
            )
            Spacer(modifier = Modifier.height(16.dp))

            // TODO: Implement Dynamic Theming Toggles
            ListItem(
                    headlineContent = { Text("Modo Oscuro", color = Color.White) },
                    supportingContent = {
                        Text(
                                "Activar colores oscuros globales",
                                color = Color.White.copy(alpha = 0.6f)
                        )
                    },
                    trailingContent = {
                        Switch(
                                checked = themeState.isDarkMode,
                                onCheckedChange = { themeViewModel.toggleDarkMode(it) }
                        )
                    },
                    colors = ListItemDefaults.colors(containerColor = Color.Transparent)
            )

            HorizontalDivider(color = Color.White.copy(alpha = 0.1f))

            ListItem(
                    headlineContent = { Text("Color Principal", color = Color.White) },
                    supportingContent = {
                        Text(
                                if (themeState.primaryColor == "#00C6FF") "Azul Neón"
                                else "Rojo Carmesí",
                                color = Color.White.copy(alpha = 0.6f)
                        )
                    },
                    colors = ListItemDefaults.colors(containerColor = Color.Transparent),
                    modifier =
                            Modifier.clickable {
                                val newColor =
                                        if (themeState.primaryColor == "#00C6FF") "#FF004D"
                                        else "#00C6FF"
                                themeViewModel.changePrimaryColor(newColor)
                            }
            )

            Spacer(modifier = Modifier.height(30.dp))

            Text(
                    text = "Cuenta de Google",
                    color = Color(0xFF00C6FF),
                    fontWeight = FontWeight.Bold,
                    style = MaterialTheme.typography.titleMedium
            )
            Spacer(modifier = Modifier.height(16.dp))

            ListItem(
                    headlineContent = { Text("Sincronizar YouTube", color = Color.White) },
                    supportingContent = {
                        Text(
                                "Estado: ${if (isConnected) "Conectado" else "No conectado"}",
                                color = Color.White.copy(alpha = 0.6f)
                        )
                    },
                    colors = ListItemDefaults.colors(containerColor = Color.Transparent)
            )

            Spacer(modifier = Modifier.height(16.dp))

            OutlinedTextField(
                    value = pcIp,
                    onValueChange = { remotePlayerViewModel.setPcIp(it) },
                    label = { Text("IP de tu PC", color = Color.White.copy(alpha = 0.5f)) },
                    modifier = Modifier.fillMaxWidth(),
                    colors =
                            OutlinedTextFieldDefaults.colors(
                                    focusedTextColor = Color.White,
                                    unfocusedTextColor = Color.White,
                                    focusedBorderColor = Color(0xFF00C6FF),
                                    unfocusedBorderColor = Color.White.copy(alpha = 0.2f)
                            ),
                    shape = RoundedCornerShape(12.dp),
                    singleLine = true
            )

            Spacer(modifier = Modifier.height(12.dp))

            Button(
                    onClick = {
                        if (isConnected) remotePlayerViewModel.disconnectFromPc()
                        else remotePlayerViewModel.connectToPc()
                    },
                    modifier = Modifier.fillMaxWidth(),
                    colors =
                            ButtonDefaults.buttonColors(
                                    containerColor =
                                            if (isConnected) Color(0xFFFF0055)
                                            else Color(0xFF00C6FF)
                            ),
                    shape = RoundedCornerShape(12.dp)
            ) {
                Text(
                        if (isConnected) "Desconectar PC" else "Conectar a PC",
                        color = Color.White,
                        fontWeight = FontWeight.Bold
                )
            }
        }
    }
}
