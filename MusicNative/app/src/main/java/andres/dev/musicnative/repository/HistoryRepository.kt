package andres.dev.musicnative.repository

import andres.dev.musicnative.service.YouTubeVideo
import android.content.Context
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.*
import androidx.datastore.preferences.preferencesDataStore
import com.google.gson.Gson
import com.google.gson.reflect.TypeToken
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

val Context.dataStore: DataStore<Preferences> by preferencesDataStore(name = "music_history")

class HistoryRepository(private val context: Context) {
    private val gson = Gson()

    private object PreferencesKeys {
        val RECENT_TRACKS = stringPreferencesKey("recent_tracks")
        val TRACK_COUNTS = stringPreferencesKey("track_counts")
    }

    // Historial de tracks (JSON string list)
    val recentTracksFlow: Flow<List<YouTubeVideo>> =
            context.dataStore.data.map { preferences ->
                val json = preferences[PreferencesKeys.RECENT_TRACKS] ?: "[]"
                val type = object : TypeToken<List<YouTubeVideo>>() {}.type
                gson.fromJson(json, type)
            }

    // Conteo de reproducciones (JSON map: videoId -> count)
    val trackCountsFlow: Flow<Map<String, Int>> =
            context.dataStore.data.map { preferences ->
                val json = preferences[PreferencesKeys.TRACK_COUNTS] ?: "{}"
                val type = object : TypeToken<Map<String, Int>>() {}.type
                gson.fromJson(json, type)
            }

    suspend fun addTrack(video: YouTubeVideo) {
        context.dataStore.edit { preferences ->
            // Actualizar recientes
            val recentJson = preferences[PreferencesKeys.RECENT_TRACKS] ?: "[]"
            val typeRecent = object : TypeToken<MutableList<YouTubeVideo>>() {}.type
            val recentList: MutableList<YouTubeVideo> = gson.fromJson(recentJson, typeRecent)

            recentList.removeAll { it.id == video.id }
            recentList.add(0, video)
            if (recentList.size > 20) {
                recentList.removeAt(recentList.size - 1)
            }
            preferences[PreferencesKeys.RECENT_TRACKS] = gson.toJson(recentList)

            // Actualizar conteo (para "Más escuchadas")
            val countJson = preferences[PreferencesKeys.TRACK_COUNTS] ?: "{}"
            val typeCounts = object : TypeToken<MutableMap<String, Int>>() {}.type
            val countsMap: MutableMap<String, Int> = gson.fromJson(countJson, typeCounts)

            val currentCount = countsMap[video.id] ?: 0
            countsMap[video.id] = currentCount + 1
            preferences[PreferencesKeys.TRACK_COUNTS] = gson.toJson(countsMap)
        }
    }
}
