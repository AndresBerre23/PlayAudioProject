package andres.dev.musicnative.service

import android.content.ComponentName
import android.content.Context
import androidx.media3.common.MediaItem
import androidx.media3.common.Player
import androidx.media3.session.MediaBrowser
import androidx.media3.session.SessionToken
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.guava.await
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

class PlaybackServiceConnection(private val context: Context) {

    private var browser: MediaBrowser? = null
    private val scope = CoroutineScope(Dispatchers.Main)
    private var positionJob: kotlinx.coroutines.Job? = null

    private val _isPlaying = MutableStateFlow(false)
    val isPlaying: StateFlow<Boolean> = _isPlaying.asStateFlow()

    private val _currentPosition = MutableStateFlow(0L)
    val currentPosition: StateFlow<Long> = _currentPosition.asStateFlow()

    private val _duration = MutableStateFlow(0L)
    val duration: StateFlow<Long> = _duration.asStateFlow()

    private val _currentMediaItem = MutableStateFlow<MediaItem?>(null)
    fun getContext() = context

    val currentMediaItem: StateFlow<MediaItem?> = _currentMediaItem.asStateFlow()

    init {
        initializeBrowser(context)
    }

    private fun initializeBrowser(context: Context) {
        scope.launch {
            val sessionToken =
                    SessionToken(context, ComponentName(context, MusicService::class.java))
            browser = MediaBrowser.Builder(context, sessionToken).buildAsync().await()
            browser?.addListener(playerListener)
            updateState()
            startPositionPolling()
        }
    }

    private fun startPositionPolling() {
        positionJob?.cancel()
        positionJob =
                scope.launch {
                    while (isActive) {
                        if (_isPlaying.value) {
                            updateState()
                        }
                        delay(1000)
                    }
                }
    }

    private val playerListener =
            object : Player.Listener {
                override fun onIsPlayingChanged(isPlaying: Boolean) {
                    _isPlaying.value = isPlaying
                }

                override fun onMediaItemTransition(mediaItem: MediaItem?, reason: Int) {
                    _currentMediaItem.value = mediaItem
                }

                override fun onPlaybackStateChanged(playbackState: Int) {
                    updateState()
                }

                override fun onPositionDiscontinuity(
                        oldPosition: Player.PositionInfo,
                        newPosition: Player.PositionInfo,
                        reason: Int
                ) {
                    updateState()
                }
            }

    private fun updateState() {
        browser?.let { player ->
            _isPlaying.value = player.isPlaying
            _currentPosition.value = player.currentPosition
            _duration.value = player.duration
            _currentMediaItem.value = player.currentMediaItem
        }
    }

    fun playAudioTracks(tracks: List<MediaItem>, startIndex: Int) {
        browser?.let { player ->
            player.setMediaItems(tracks, startIndex, 0)
            player.prepare()
            player.play()
        }
    }

    fun playTrack(track: MediaItem) {
        scope.launch {
            // Esperar un poco si el browser es nulo (inicializando)
            var attempts = 0
            while (browser == null && attempts < 10) {
                delay(200)
                attempts++
            }

            browser?.let { player ->
                player.setMediaItem(track)
                player.prepare()
                player.play()
                _currentMediaItem.value = track
                updateState()
            }
        }
    }

    fun play() {
        browser?.play()
    }

    fun pause() {
        browser?.pause()
    }

    fun skipToNext() {
        browser?.seekToNextMediaItem()
    }

    fun skipToPrevious() {
        browser?.seekToPreviousMediaItem()
    }

    fun seekTo(position: Long) {
        browser?.seekTo(position)
    }

    fun release() {
        browser?.removeListener(playerListener)
        browser?.release()
        browser = null
    }

    fun clearPlaylist() {
        browser?.clearMediaItems()
    }

    fun addTrackToPlaylist(track: MediaItem) {
        if (_currentMediaItem.value == null) {
            _currentMediaItem.value = track
        }
        browser?.addMediaItem(track)
    }
}
