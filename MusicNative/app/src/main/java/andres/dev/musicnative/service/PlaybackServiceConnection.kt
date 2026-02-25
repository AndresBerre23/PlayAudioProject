package andres.dev.musicnative.service

import android.content.ComponentName
import android.content.Context
import androidx.media3.common.DeviceInfo
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.Player
import androidx.media3.session.MediaBrowser
import androidx.media3.session.SessionToken
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.guava.await
import kotlinx.coroutines.launch

class PlaybackServiceConnection(context: Context) {

    private var browser: MediaBrowser? = null
    private val scope = CoroutineScope(Dispatchers.Main)

    private val _isPlaying = MutableStateFlow(false)
    val isPlaying: StateFlow<Boolean> = _isPlaying.asStateFlow()

    private val _currentPosition = MutableStateFlow(0L)
    val currentPosition: StateFlow<Long> = _currentPosition.asStateFlow()
    
    private val _duration = MutableStateFlow(0L)
    val duration: StateFlow<Long> = _duration.asStateFlow()

    private val _currentMediaItem = MutableStateFlow<MediaItem?>(null)
    val currentMediaItem: StateFlow<MediaItem?> = _currentMediaItem.asStateFlow()

    init {
        initializeBrowser(context)
    }

    private fun initializeBrowser(context: Context) {
        scope.launch {
            val sessionToken = SessionToken(
                context,
                ComponentName(context, MusicService::class.java)
            )
            browser = MediaBrowser.Builder(context, sessionToken).buildAsync().await()
            browser?.addListener(playerListener)
            updateState()
        }
    }

    private val playerListener = object : Player.Listener {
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
}
