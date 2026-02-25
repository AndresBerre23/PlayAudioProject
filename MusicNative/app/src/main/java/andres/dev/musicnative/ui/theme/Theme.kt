package andres.dev.musicnative.ui.theme

import android.app.Activity
import android.os.Build
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.dynamicDarkColorScheme
import androidx.compose.material3.dynamicLightColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.graphics.Color
import andres.dev.musicnative.ui.viewmodels.ThemeState

fun Color.Companion.parse(colorString: String): Color = 
    runCatching { Color(android.graphics.Color.parseColor(colorString)) }.getOrDefault(Color(0xFF00C6FF))

private val DarkColorScheme = darkColorScheme(
    primary = Purple80,
    secondary = PurpleGrey80,
    tertiary = Pink80
)

private val LightColorScheme = lightColorScheme(
    primary = Purple40,
    secondary = PurpleGrey40,
    tertiary = Pink40

    /* Other default colors to override
    background = Color(0xFFFFFBFE),
    surface = Color(0xFFFFFBFE),
    onPrimary = Color.White,
    onSecondary = Color.White,
    onTertiary = Color.White,
    onBackground = Color(0xFF1C1B1F),
    onSurface = Color(0xFF1C1B1F),
    */
)

@Composable
fun MusicNativeTheme(
    themeState: ThemeState = ThemeState(),
    darkTheme: Boolean = themeState.isDarkMode,
    // Dynamic color is available on Android 12+
    dynamicColor: Boolean = true,
    content: @Composable () -> Unit
) {
    val customPrimary = Color.parse(themeState.primaryColor)
    val customBackground = Color.parse(themeState.secondaryColor)

    val colorScheme = when {
        dynamicColor && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S -> {
            val context = LocalContext.current
            if (darkTheme) dynamicDarkColorScheme(context).copy(primary = customPrimary, background = customBackground) else dynamicLightColorScheme(context).copy(primary = customPrimary, background = customBackground)
        }

        darkTheme -> DarkColorScheme.copy(primary = customPrimary, background = customBackground)
        else -> LightColorScheme.copy(primary = customPrimary, background = customBackground)
    }

    MaterialTheme(
        colorScheme = colorScheme,
        typography = Typography,
        content = content
    )
}