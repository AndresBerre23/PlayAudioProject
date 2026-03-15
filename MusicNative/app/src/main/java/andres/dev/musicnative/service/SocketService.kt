package andres.dev.musicnative.service

import android.util.Log
import com.google.gson.Gson
import java.util.concurrent.TimeUnit
import okhttp3.*

class SocketService {
    private val client = OkHttpClient.Builder().readTimeout(0, TimeUnit.MILLISECONDS).build()
    private var webSocket: WebSocket? = null
    private val gson = Gson()

    var onConnectionChange: ((Boolean) -> Unit)? = null

    fun connect(ip: String, port: Int = 8080) {
        val request = Request.Builder().url("ws://$ip:$port").build()

        webSocket =
                client.newWebSocket(
                        request,
                        object : WebSocketListener() {
                            override fun onOpen(webSocket: WebSocket, response: Response) {
                                Log.d("SocketService", "Conectado al PC")
                                onConnectionChange?.invoke(true)
                            }

                            override fun onMessage(webSocket: WebSocket, text: String) {
                                Log.d("SocketService", "Mensaje recibido: $text")
                                // TODO: Manejar estados recibidos si es necesario
                            }

                            override fun onClosing(
                                    webSocket: WebSocket,
                                    code: Int,
                                    reason: String
                            ) {
                                onConnectionChange?.invoke(false)
                            }

                            override fun onFailure(
                                    webSocket: WebSocket,
                                    t: Throwable,
                                    response: Response?
                            ) {
                                Log.e("SocketService", "Error conexión: ${t.message}")
                                onConnectionChange?.invoke(false)
                            }
                        }
                )
    }

    fun disconnect() {
        webSocket?.close(1000, "Desconexión manual")
        webSocket = null
    }

    private fun send(data: Map<String, Any>) {
        val json = gson.toJson(data)
        webSocket?.send(json)
    }

    fun playMusic(url: String) {
        send(mapOf("type" to "MUSIC_PLAY", "url" to url))
    }

    fun pauseMusic() {
        send(mapOf("type" to "MUSIC_PAUSE"))
    }

    fun setVolume(value: Int) {
        send(mapOf("type" to "SET_VOLUME", "value" to value))
    }
}
