package andres.dev.musicnative.ui.viewmodels

import andres.dev.musicnative.repository.HistoryRepository
import andres.dev.musicnative.service.SocketService
import andres.dev.musicnative.service.YouTubeVideo
import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

class RemotePlayerViewModel(application: Application) : AndroidViewModel(application) {
    private val socketService = SocketService()
    private val historyRepository = HistoryRepository(application)

    private val _isConnected = MutableStateFlow(false)
    val isConnected: StateFlow<Boolean> = _isConnected.asStateFlow()

    private val _pcIp = MutableStateFlow("")
    val pcIp: StateFlow<String> = _pcIp.asStateFlow()

    val recentTracks = historyRepository.recentTracksFlow
    val trackCounts = historyRepository.trackCountsFlow

    init {
        socketService.onConnectionChange = { connected -> _isConnected.value = connected }
        // Cargar IP guardada si fuera necesario (usualmente se hace vía preferences)
    }

    fun setPcIp(ip: String) {
        _pcIp.value = ip
    }

    fun connectToPc() {
        if (_pcIp.value.isNotBlank()) {
            socketService.connect(_pcIp.value)
        }
    }

    fun disconnectFromPc() {
        socketService.disconnect()
    }

    fun playTrack(video: YouTubeVideo) {
        viewModelScope.launch {
            // Guardar en historial
            historyRepository.addTrack(video)

            // Si está conectado, reproducir en PC
            if (_isConnected.value) {
                val url = "https://www.youtube.com/watch?v=${video.id}"
                socketService.playMusic(url)
            }
        }
    }

    fun pauseMusic() {
        if (_isConnected.value) {
            socketService.pauseMusic()
        }
    }
}
