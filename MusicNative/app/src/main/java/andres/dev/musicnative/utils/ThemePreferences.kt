package andres.dev.musicnative.utils

import android.content.Context
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

// Extensión para obtener instancia Singleton rápida de DataStore
val Context.dataStore: DataStore<Preferences> by preferencesDataStore(name = "settings")

class ThemePreferences(private val context: Context) {

    companion object {
        val DARK_MODE_KEY = booleanPreferencesKey("dark_mode")
        val PRIMARY_COLOR_KEY = stringPreferencesKey("primary_color")
        val SECONDARY_COLOR_KEY = stringPreferencesKey("secondary_color")
    }

    // Obtener Flows de la base de datos
    val isDarkMode: Flow<Boolean> = context.dataStore.data.map { preferences ->
        preferences[DARK_MODE_KEY] ?: true // Por defecto: Dark Mode Activado
    }

    val primaryColor: Flow<String> = context.dataStore.data.map { preferences ->
        preferences[PRIMARY_COLOR_KEY] ?: "#00C6FF" // Color neón azul (Fluter Base)
    }
    
    val secondaryColor: Flow<String> = context.dataStore.data.map { preferences ->
        preferences[SECONDARY_COLOR_KEY] ?: "#0F0F1A" // Fondo Base Neón Dark
    }

    // Funciones para guardar en DataStore
    suspend fun saveDarkMode(isDarkMode: Boolean) {
        context.dataStore.edit { preferences ->
            preferences[DARK_MODE_KEY] = isDarkMode
        }
    }

    suspend fun savePrimaryColor(colorHex: String) {
        context.dataStore.edit { preferences ->
            preferences[PRIMARY_COLOR_KEY] = colorHex
        }
    }
    
    suspend fun saveSecondaryColor(colorHex: String) {
        context.dataStore.edit { preferences ->
            preferences[SECONDARY_COLOR_KEY] = colorHex
        }
    }
}
