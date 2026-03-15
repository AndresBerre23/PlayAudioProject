package andres.dev.musicnative.service

import android.util.Log
import andres.dev.musicnative.BuildConfig
import com.google.gson.Gson
import com.google.gson.JsonArray
import com.google.gson.JsonObject
import java.net.InetAddress
import java.security.SecureRandom
import java.security.cert.X509Certificate
import java.util.concurrent.TimeUnit
import javax.net.ssl.SSLContext
import javax.net.ssl.TrustManager
import javax.net.ssl.X509TrustManager
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.Dns
import okhttp3.OkHttpClient
import okhttp3.Protocol
import okhttp3.Request
import okhttp3.ConnectionPool

data class YouTubeVideo(
        val id: String,
        val title: String,
        val author: String,
        val thumbnailUrl: String,
        val durationText: String
)

data class YouTubePlaylist(
        val id: String,
        val title: String,
        val author: String,
        val thumbnailUrl: String,
        val videoCount: String
)

class YouTubeScraperService {
    private val client = createOkHttpClient(false)
    private val unsafeClient = createOkHttpClient(true)
    private val gson = Gson()
    private val TAG = "YouTubeScraper"
    private val USER_AGENT =
            "Mozilla/5.0 (Linux; Android 13; SM-G998B) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/116.0.0.0 Mobile Safari/537.36"
    
    // API Key de YouTube Data API v3
    private val youtubeApiKey = BuildConfig.YOUTUBE_API_KEY

    // Cache de instancias dinámicas
    private var instanciasPipedCache = mutableListOf<String>()
    private var instanciasInvidiousCache = mutableListOf<String>()
    private var ultimoRefrescoCache = 0L
    private val CACHE_EXPIRACION = 1000 * 60 * 30 // 30 minutos

    // Implementación de DNS personalizada con IPs verificadas y actualizadas
    private class SuperDns : Dns {
        private val ipsManuales =
                mapOf(
                        // Piped instances - IPs verificadas 2026
                        "piped-instances.777.tf" to listOf("104.21.73.181", "172.67.155.151"),
                        "api.piped.yt" to listOf("172.66.43.139", "172.66.45.78"),
                        "pipedapi.kavin.rocks" to listOf("130.61.168.106", "104.21.31.139"),
                        "pipedapi.moomoo.me" to listOf("195.201.218.49", "172.66.43.139"),
                        "pipedapi.tokhmi.xyz" to listOf("104.244.76.69", "172.66.43.139"),
                        "pipedapi.adminforge.de" to listOf("172.66.43.139"),
                        "piped-api.lunar.icu" to listOf("172.67.163.220", "104.21.57.185"),
                        "api-piped.mha.fi" to listOf("104.21.40.71", "172.67.135.214"),
                        "pipedapi.drgns.space" to listOf("172.67.199.201", "104.21.5.176"),
                        "pipedapi.pbleo.me" to listOf("172.66.43.139"),
                        "watchapi.whatever.social" to listOf("5.75.245.55"),
                        // Invidious instances - IPs verificadas
                        "api.invidious.io" to listOf("172.67.150.117", "104.21.33.11"),
                        "yewtu.be" to listOf("104.244.72.25", "194.164.72.84"),
                        "inv.nadeko.net" to listOf("186.105.167.103"),
                        "invidious.perennialte.ch" to listOf("144.76.69.110"),
                        "inv.tux.pizza" to listOf("45.61.184.135"),
                        "invidious.flokinet.to" to listOf("185.247.224.4"),
                        "iv.ggtyler.dev" to listOf("172.66.43.139"),
                        "invidious.snopyta.org" to listOf("172.66.43.139"),
                        "invidious.io.lol" to listOf("172.66.43.139"),
                        "invidious.slipfox.xyz" to listOf("172.66.43.139")
                )

        override fun lookup(hostname: String): List<InetAddress> {
            val manual = ipsManuales[hostname]
            if (manual != null) {
                Log.d("SuperDns", "Resolución manual (Blindada) para $hostname")
                return manual.map { InetAddress.getByName(it) }
            }
            return try {
                Dns.SYSTEM.lookup(hostname)
            } catch (e: Exception) {
                Log.w(
                        "SuperDns",
                        "Fallo DNS sistema para $hostname, intentando resolución de emergencia..."
                )
                // Si falla el sistema, podemos intentar devolver una IP de Cloudflare o Google si
                // sospechamos bloqueo total
                throw e
            }
        }
    }

    companion object {
        private fun createOkHttpClient(unsafe: Boolean): OkHttpClient {
            val builder =
                    OkHttpClient.Builder()
                            .connectTimeout(20, TimeUnit.SECONDS)
                            .readTimeout(20, TimeUnit.SECONDS)
                            .writeTimeout(20, TimeUnit.SECONDS)
                            .retryOnConnectionFailure(true)
                            .connectionPool(ConnectionPool(5, 5, TimeUnit.MINUTES))
                            .protocols(listOf(Protocol.HTTP_1_1))
                            .dns(SuperDns())

            if (unsafe) {
                try {
                    val trustAllCerts =
                            arrayOf<TrustManager>(
                                    object : X509TrustManager {
                                        override fun checkClientTrusted(
                                                chain: Array<out X509Certificate>?,
                                                authType: String?
                                        ) {}
                                        override fun checkServerTrusted(
                                                chain: Array<out X509Certificate>?,
                                                authType: String?
                                        ) {}
                                        override fun getAcceptedIssuers(): Array<X509Certificate> =
                                                arrayOf()
                                    }
                            )
                    val sslContext = SSLContext.getInstance("TLS")
                    sslContext.init(null, trustAllCerts, SecureRandom())
                    builder.sslSocketFactory(
                            sslContext.socketFactory,
                            trustAllCerts[0] as X509TrustManager
                    )
                    builder.hostnameVerifier { _, _ -> true }
                } catch (e: Exception) {
                    Log.e("YouTubeScraper", "SSL Init Error: ${e.message}")
                }
            }
            return builder.build()
        }
    }

    suspend fun buscar(query: String): Pair<List<YouTubeVideo>, List<YouTubePlaylist>> =
            withContext(Dispatchers.IO) {
                Log.d(TAG, "Iniciando búsqueda: $query")
                
                // 1. Intentar primero con API oficial de YouTube
                if (youtubeApiKey.isNotEmpty()) {
                    val apiResult = buscarConApiOficial(query)
                    if (apiResult.first.isNotEmpty() || apiResult.second.isNotEmpty()) {
                        Log.d(TAG, "Búsqueda con API oficial exitosa: ${apiResult.first.size} videos, ${apiResult.second.size} playlists")
                        return@withContext apiResult
                    }
                }
                
                // 2. Fallback: scraping directo de YouTube
                val directResult = intentarBusquedaDirecta(query)
                if (directResult.first.isNotEmpty()) return@withContext directResult
                
                // 3. Fallback final: Invidious
                intentarBusquedaInvidious(query)
            }
    
    // Búsqueda usando YouTube Data API v3 (oficial)
    private suspend fun buscarConApiOficial(query: String): Pair<List<YouTubeVideo>, List<YouTubePlaylist>> {
        if (youtubeApiKey.isEmpty()) {
            Log.w(TAG, "API Key de YouTube no configurada")
            return Pair(emptyList(), emptyList())
        }
        
        Log.d(TAG, "Buscando con API oficial de YouTube...")
        
        try {
            val encodedQuery = java.net.URLEncoder.encode(query, "UTF-8")
            
            // Buscar videos
            val videosUrl = "https://www.googleapis.com/youtube/v3/search?part=snippet&maxResults=20&q=$encodedQuery&type=video&key=$youtubeApiKey"
            val videosRequest = Request.Builder().url(videosUrl).build()
            
            val videos = mutableListOf<YouTubeVideo>()
            
            client.newCall(videosRequest).execute().use { response ->
                if (response.isSuccessful) {
                    val body = response.body?.string()
                    if (body != null) {
                        val root = com.google.gson.JsonParser.parseString(body).asJsonObject
                        val items = root.getAsJsonArray("items")
                        items?.forEach { item ->
                            try {
                                val obj = item.asJsonObject
                                val id = obj.get("id").asJsonObject.get("videoId").asString
                                val snippet = obj.get("snippet").asJsonObject
                                val title = snippet.get("title").asString
                                val channel = snippet.get("channelTitle").asString
                                val thumbnail = snippet.get("thumbnails").asJsonObject
                                val thumbUrl = if (thumbnail.has("medium")) {
                                    thumbnail.get("medium").asJsonObject.get("url").asString
                                } else {
                                    thumbnail.get("default").asJsonObject.get("url").asString
                                }
                                videos.add(YouTubeVideo(id, title, channel, thumbUrl, ""))
                            } catch (e: Exception) {
                                Log.w(TAG, "Error parseando video de API: ${e.message}")
                            }
                        }
                    }
                } else {
                    Log.w(TAG, "Error en API de YouTube: ${response.code}")
                }
            }
            
            // Buscar playlists
            val playlistsUrl = "https://www.googleapis.com/youtube/v3/search?part=snippet&maxResults=10&q=$encodedQuery&type=playlist&key=$youtubeApiKey"
            val playlistsRequest = Request.Builder().url(playlistsUrl).build()
            
            val playlists = mutableListOf<YouTubePlaylist>()
            
            client.newCall(playlistsRequest).execute().use { response ->
                if (response.isSuccessful) {
                    val body = response.body?.string()
                    if (body != null) {
                        val root = com.google.gson.JsonParser.parseString(body).asJsonObject
                        val items = root.getAsJsonArray("items")
                        items?.forEach { item ->
                            try {
                                val obj = item.asJsonObject
                                val id = obj.get("id").asJsonObject.get("playlistId").asString
                                val snippet = obj.get("snippet").asJsonObject
                                val title = snippet.get("title").asString
                                val channel = snippet.get("channelTitle").asString
                                val thumbnail = snippet.get("thumbnails").asJsonObject
                                val thumbUrl = if (thumbnail.has("medium")) {
                                    thumbnail.get("medium").asJsonObject.get("url").asString
                                } else {
                                    thumbnail.get("default").asJsonObject.get("url").asString
                                }
                                playlists.add(YouTubePlaylist(id, title, channel, thumbUrl, ""))
                            } catch (e: Exception) {
                                Log.w(TAG, "Error parseando playlist de API: ${e.message}")
                            }
                        }
                    }
                }
            }
            
            Log.d(TAG, "API oficial retornó: ${videos.size} videos, ${playlists.size} playlists")
            return Pair(videos, playlists)
            
        } catch (e: Exception) {
            Log.e(TAG, "Error en búsqueda con API oficial: ${e.message}")
            return Pair(emptyList(), emptyList())
        }
    }

    private suspend fun intentarBusquedaDirecta(
            query: String
    ): Pair<List<YouTubeVideo>, List<YouTubePlaylist>> {
        val encodedQuery = java.net.URLEncoder.encode(query, "UTF-8")
        val url = "https://www.youtube.com/results?search_query=$encodedQuery"
        val request =
                Request.Builder()
                        .url(url)
                        .header("User-Agent", USER_AGENT)
                        .header("Accept-Language", "es-ES,es;q=0.9")
                        .build()

        return try {
            client.newCall(request).execute().use { response ->
                if (!response.isSuccessful) return Pair(emptyList(), emptyList())
                val html = response.body?.string() ?: ""
                val regex = "var ytInitialData = (\\{.*?\\});</script>".toRegex()
                val matchResult = regex.find(html)
                val jsonStr = matchResult?.groups?.get(1)?.value ?: ""
                if (jsonStr.isEmpty()) return@intentarBusquedaDirecta Pair(emptyList(), emptyList())
                analizarDatosBusqueda(jsonStr)
            }
        } catch (e: Exception) {
            Pair(emptyList(), emptyList())
        }
    }

    private suspend fun intentarBusquedaInvidious(
            query: String
    ): Pair<List<YouTubeVideo>, List<YouTubePlaylist>> {
        val instances = listOf("inv.nadeko.net", "yewtu.be", "iv.ggtyler.dev")
        val encodedQuery = java.net.URLEncoder.encode(query, "UTF-8")
        for (host in instances) {
            val url = "https://$host/api/v1/search?q=$encodedQuery"
            val request = Request.Builder().url(url).header("User-Agent", USER_AGENT).build()
            try {
                val responseBody =
                        intentarSolicitudRaw(client, request)
                                ?: intentarSolicitudRaw(unsafeClient, request)
                if (responseBody != null) {
                    val videos = mutableListOf<YouTubeVideo>()
                    val array = com.google.gson.JsonParser.parseString(responseBody).asJsonArray
                    array.forEach { element ->
                        val obj = element.asJsonObject
                        if (obj.get("type")?.asString == "video") {
                            videos.add(
                                    YouTubeVideo(
                                            id = obj.get("videoId")?.asString ?: "",
                                            title = obj.get("title")?.asString ?: "",
                                            author = obj.get("author")?.asString ?: "",
                                            thumbnailUrl =
                                                    obj.getAsJsonArray("videoThumbnails")
                                                            ?.get(0)
                                                            ?.asJsonObject
                                                            ?.get("url")
                                                            ?.asString
                                                            ?: "",
                                            durationText = ""
                                    )
                            )
                        }
                    }
                    if (videos.isNotEmpty()) return Pair(videos, emptyList())
                }
            } catch (e: Exception) {}
        }
        return Pair(emptyList(), emptyList())
    }

    suspend fun obtenerUrlStream(videoId: String): String =
            withContext(Dispatchers.IO) {
                Log.d(TAG, "Solicitando stream (Dinámico) para: $videoId")

                // 1. Piped (Descubrimiento dinámico)
                val pipedStream = obtenerStreamDesdePiped(videoId)
                if (pipedStream.isNotEmpty()) return@withContext pipedStream

                // 2. Invidious (Fallback dinámico)
                val invidiousStream = obtenerStreamDesdeInvidious(videoId)
                if (invidiousStream.isNotEmpty()) return@withContext invidiousStream

                // 3. Fallback final: Intentar stream directo de YouTube
                Log.d(TAG, "Piped e Invidious fallaron. Intentando stream directo de YouTube...")
                obtenerStreamDirectoYouTube(videoId)
            }

    // Método alternativo: obtener stream directamente de YouTube
    private suspend fun obtenerStreamDirectoYouTube(videoId: String): String {
        Log.d(TAG, "Intentando obtener stream directo para: $videoId")
        
        // MÉTODO 1: Intentar con API de YouTube a través de un servicio de terceros
        try {
            // Usar la API de yourchuck - un servicio que extrae streams de YouTube
            val url = "https://www.yourchuck.com/api/youtube?url=https://www.youtube.com/watch?v=$videoId"
            val request = Request.Builder()
                .url(url)
                .header("User-Agent", USER_AGENT)
                .build()
            
            client.newCall(request).execute().use { response ->
                if (response.isSuccessful) {
                    val body = response.body?.string()
                    if (body != null && body.contains("url")) {
                        val regex = "\"url\":\"([^\"]+)\"".toRegex()
                        val match = regex.find(body)
                        if (match != null) {
                            val streamUrl = match.groupValues[1].replace("\\/", "/")
                            Log.i(TAG, "¡Éxito con yourchuck!")
                            return streamUrl
                        }
                    }
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error yourchuck: ${e.message}")
        }
        
        // MÉTODO 2: Intentar con Invidious API de otra forma
        try {
            val url = "https://invidious.fdn.fr/api/v1/videos/$videoId?fields=adaptiveFormats"
            val request = Request.Builder()
                .url(url)
                .header("User-Agent", USER_AGENT)
                .build()
            
            unsafeClient.newCall(request).execute().use { response ->
                if (response.isSuccessful) {
                    val body = response.body?.string()
                    if (body != null) {
                        val root = com.google.gson.JsonParser.parseString(body).asJsonObject
                        val audioStreams = root.getAsJsonArray("adaptiveFormats")
                            ?.filter { it.asJsonObject.get("type")?.asString?.startsWith("audio/") == true }
                        
                        if (audioStreams != null && audioStreams.isNotEmpty()) {
                            val mejor = audioStreams.maxByOrNull { 
                                it.asJsonObject.get("bitrate")?.asInt ?: 0 
                            }
                            val streamUrl = mejor?.asJsonObject?.get("url")?.asString
                            if (!streamUrl.isNullOrEmpty()) {
                                Log.i(TAG, "¡Éxito con invidious.fdn.fr!")
                                return streamUrl
                            }
                        }
                    }
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error invidious.fdn.fr: ${e.message}")
        }
        
        // Último intento: devolver URL básica
        val videoUrl = "https://www.youtube.com/watch?v=$videoId"
        Log.d(TAG, "Usando URL directa: $videoUrl")
        return videoUrl
    }

    private suspend fun refrescarInstanciasSiEsNecesario() {
        val ahora = System.currentTimeMillis()
        if (ahora - ultimoRefrescoCache > CACHE_EXPIRACION || instanciasPipedCache.isEmpty()) {
            Log.d(TAG, "Refrescando cache de instancias (Timeout: 20s)...")

            // Piped
            try {
                val req =
                        Request.Builder()
                                .url("https://piped-instances.777.tf/instances.json")
                                .header("Accept", "application/json")
                                .build()
                // Forzamos uso de unsafeClient para el descubrimiento también
                var resp =
                        try {
                            unsafeClient.newCall(req).execute()
                        } catch (e: javax.net.ssl.SSLHandshakeException) {
                            Log.w(TAG, "Fallo SSL en descubrimiento Piped, intentando HTTP...")
                            val httpUrl = "http://piped-instances.777.tf/instances.json"
                            val httpReq = req.newBuilder().url(httpUrl).build()
                            unsafeClient.newCall(httpReq).execute()
                        } catch (e: Exception) {
                            Log.w(TAG, "Error en descubrimiento Piped (HTTPS): ${e.message}")
                            null
                        }

                resp?.use { response ->
                    if (response.isSuccessful &&
                                    response.header("Content-Type")?.contains("application/json") ==
                                            true
                    ) {
                        val body = response.body?.string()
                        if (body != null) {
                            val root = com.google.gson.JsonParser.parseString(body).asJsonObject
                            val instancesArr = root.getAsJsonArray("instances")
                            val nuevasInstancias = mutableListOf<String>()
                            instancesArr?.forEach {
                                val obj = it.asJsonObject
                                val api = obj.get("api_endpoint")?.asString
                                val activa = obj.get("active")?.asBoolean ?: true
                                if (!api.isNullOrEmpty() && activa) {
                                    nuevasInstancias.add(
                                            api.removePrefix("https://").removeSuffix("/")
                                    )
                                }
                            }
                            if (nuevasInstancias.isNotEmpty()) {
                                instanciasPipedCache = nuevasInstancias
                                Log.d(
                                        TAG,
                                        "Instancias Piped dinámicas: ${instanciasPipedCache.size}"
                                )
                            }
                        }
                    }
                }
            } catch (e: java.net.UnknownHostException) {
                Log.w(TAG, "DNS Fallido en Piped (Discovery), se usarán locales.")
            } catch (e: Exception) {
                Log.w(TAG, "Fallo descubrimiento Piped: ${e.message}")
            }

            // Invidious
            try {
                val req =
                        Request.Builder()
                                .url("https://api.invidious.io/instances.json?sort_by=health")
                                .header("Accept", "application/json")
                                .build()
                var respInvidious =
                        try {
                            unsafeClient.newCall(req).execute()
                        } catch (e: javax.net.ssl.SSLHandshakeException) {
                            Log.w(TAG, "Fallo SSL en descubrimiento Invidious, intentando HTTP...")
                            val httpUrl = "http://api.invidious.io/instances.json?sort_by=health"
                            val httpReq = req.newBuilder().url(httpUrl).build()
                            unsafeClient.newCall(httpReq).execute()
                        } catch (e: Exception) {
                            Log.w(TAG, "Error en descubrimiento Invidious (HTTPS): ${e.message}")
                            null
                        }

                respInvidious?.use { resp ->
                    if (resp.isSuccessful &&
                                    resp.header("Content-Type")?.contains("application/json") ==
                                            true
                    ) {
                        val body = resp.body?.string()
                        if (body != null) {
                            val array = com.google.gson.JsonParser.parseString(body).asJsonArray
                            val nuevasInstancias = mutableListOf<String>()
                            array?.forEach {
                                val obj = it.asJsonArray.get(1).asJsonObject
                                val uri = obj.get("uri")?.asString
                                val health =
                                        obj.get("health")?.asJsonObject?.get("score")?.asFloat ?: 0f
                                if (!uri.isNullOrEmpty() && health > 80f) {
                                    nuevasInstancias.add(
                                            uri.removePrefix("https://").removeSuffix("/")
                                    )
                                }
                            }
                            if (nuevasInstancias.isNotEmpty()) {
                                instanciasInvidiousCache = nuevasInstancias
                                Log.d(
                                        TAG,
                                        "Instancias Invidious dinámicas: ${instanciasInvidiousCache.size}"
                                )
                            }
                        }
                    }
                }
            } catch (e: java.net.UnknownHostException) {
                Log.w(TAG, "DNS Fallido en Invidious (Discovery), se usarán locales.")
            } catch (e: Exception) {
                Log.w(TAG, "Fallo descubrimiento Invidious: ${e.message}")
            }

            ultimoRefrescoCache = ahora
        }
    }

    private suspend fun obtenerStreamDesdePiped(videoId: String): String {
        refrescarInstanciasSiEsNecesario()

        // Instancias de Piped - más opciones para mayor probabilidad de éxito
        val locales =
                listOf(
                        "api.piped.yt",
                        "pipedapi.kavin.rocks", 
                        "pipedapi.moomoo.me",
                        "piped-api.lunar.icu",
                        "api-piped.mha.fi",
                        "pipedapi.tokhmi.xyz",
                        "watchapi.whatever.social",
                        "piped.adminforge.de",
                        "piped.hyperchicken.org",
                        "piped.mint.lgbt"
                )

        val instances =
                if (instanciasPipedCache.isNotEmpty()) {
                    (instanciasPipedCache + locales).distinct().shuffled().take(12)
                } else {
                    locales.shuffled()
                }

        for (host in instances) {
            Log.d(TAG, "Intentando Piped (Unsafe): $host")
            try {
                val url = "https://$host/streams/$videoId"
                val request =
                        Request.Builder()
                                .url(url)
                                .header("User-Agent", USER_AGENT)
                                .header("Accept", "application/json")
                                .build()

                // Bypass SSL forzado para saltar errores de certificado
                var response =
                        try {
                            unsafeClient.newCall(request).execute()
                        } catch (e: javax.net.ssl.SSLHandshakeException) {
                            Log.w(TAG, "Fallo SSL en $host, intentando fallback HTTP...")
                            val httpUrl = url.replace("https://", "http://")
                            val httpRequest = request.newBuilder().url(httpUrl).build()
                            unsafeClient.newCall(httpRequest).execute()
                        } catch (e: Exception) {
                            Log.w(TAG, "Error crítico en $host: ${e.message}")
                            null
                        }

                response?.use { resp ->
                    if (resp.isSuccessful &&
                                    resp.header("Content-Type")?.contains("application/json") ==
                                            true
                    ) {
                        val body = resp.body?.string()
                        if (body != null) {
                            val root = com.google.gson.JsonParser.parseString(body).asJsonObject
                            val audio = root.getAsJsonArray("audioStreams")
                            if (audio != null && audio.size() > 0) {
                                val mejor =
                                        audio.maxByOrNull {
                                            it.asJsonObject.get("bitrate")?.asInt ?: 0
                                        }
                                val streamUrl = mejor?.asJsonObject?.get("url")?.asString
                                if (!streamUrl.isNullOrEmpty()) {
                                    Log.i(TAG, "¡Éxito Piped! ($host)")
                                    return streamUrl
                                }
                            }
                        }
                    }
                }
            } catch (e: Exception) {
                Log.w(TAG, "Salto de Piped $host: ${e.message}")
            }
        }
        return ""
    }

    private suspend fun obtenerStreamDesdeInvidious(videoId: String): String {
        refrescarInstanciasSiEsNecesario()

        val locales =
                listOf(
                        "inv.nadeko.net",
                        "invidious.perennialte.ch",
                        "yewtu.be",
                        "iv.ggtyler.dev",
                        "invidious.snopyta.org",
                        "invidious.slipfox.xyz",
                        "invidious.flokinet.to",
                        "inv.tux.pizza",
                        "invidious.io.lol"
                )

        val instances =
                if (instanciasInvidiousCache.isNotEmpty()) {
                    (instanciasInvidiousCache + locales).distinct().shuffled().take(12)
                } else {
                    locales.shuffled()
                }

        for (host in instances) {
            Log.d(TAG, "Intentando Invidious (Unsafe): $host")
            try {
                val url = "https://$host/api/v1/videos/$videoId?fields=adaptiveFormats"
                val request =
                        Request.Builder()
                                .url(url)
                                .header("User-Agent", USER_AGENT)
                                .header("Accept", "application/json")
                                .build()

                // Bypass SSL forzado aquí también
                var response =
                        try {
                            unsafeClient.newCall(request).execute()
                        } catch (e: javax.net.ssl.SSLHandshakeException) {
                            Log.w(TAG, "Fallo SSL en Invidious $host, intentando fallback HTTP...")
                            val httpUrl = url.replace("https://", "http://")
                            val httpRequest = request.newBuilder().url(httpUrl).build()
                            unsafeClient.newCall(httpRequest).execute()
                        } catch (e: Exception) {
                            Log.w(TAG, "Error crítico en Invidious $host: ${e.message}")
                            null
                        }

                response?.use { resp ->
                    if (resp.isSuccessful &&
                                    resp.header("Content-Type")?.contains("application/json") ==
                                            true
                    ) {
                        val body = resp.body?.string()
                        if (body != null) {
                            val root = com.google.gson.JsonParser.parseString(body).asJsonObject
                            val audioStream =
                                    root.getAsJsonArray("adaptiveFormats")
                                            ?.filter {
                                                it.asJsonObject
                                                        .get("type")
                                                        ?.asString
                                                        ?.startsWith("audio/") == true
                                            }
                                            ?.maxByOrNull {
                                                it.asJsonObject.get("bitrate")?.asInt ?: 0
                                            }
                                            ?.asJsonObject
                                            ?.get("url")
                                            ?.asString
                            if (!audioStream.isNullOrEmpty()) {
                                Log.i(TAG, "¡Éxito Invidious! ($host)")
                                return audioStream
                            }
                        }
                    }
                }
            } catch (e: Exception) {
                Log.w(TAG, "Salto de Invidious $host: ${e.message}")
            }
        }
        return ""
    }

    private fun intentarSolicitudStream(c: OkHttpClient, r: Request, key: String): String? {
        return try {
            c.newCall(r).execute().use { resp ->
                val body = resp.body?.string() ?: ""
                if (resp.isSuccessful) {
                    val json = com.google.gson.JsonParser.parseString(body).asJsonObject
                    if (json.has(key)) json.get(key).asString else null
                } else {
                    Log.w(TAG, "Error HTTP ${resp.code} en ${r.url}: $body")
                    null
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "Fallo de conexión: ${e.message}")
            null
        }
    }

    private fun intentarSolicitudRaw(c: OkHttpClient, r: Request): String? {
        return try {
            c.newCall(r).execute().use { if (it.isSuccessful) it.body?.string() else null }
        } catch (e: Exception) {
            null
        }
    }

    // Obtiene los videos de una playlist pública de YouTube
    suspend fun obtenerVideosLista(playlistId: String): List<YouTubeVideo> =
            withContext(Dispatchers.IO) {
                val encodedId = java.net.URLEncoder.encode(playlistId, "UTF-8")
                val url = "https://www.youtube.com/playlist?list=$encodedId"
                val request =
                        Request.Builder()
                                .url(url)
                                .header("User-Agent", USER_AGENT)
                                .header("Accept-Language", "es-ES,es;q=0.9")
                                .build()
                try {
                    client.newCall(request).execute().use { response ->
                        if (response.isSuccessful) {
                            val html = response.body?.string() ?: ""
                            val regex = "var ytInitialData = (\\{.*?\\});</script>".toRegex()
                            val jsonStr = regex.find(html)?.groups?.get(1)?.value ?: ""
                            if (jsonStr.isNotEmpty()) {
                                val result = analizarDatosLista(jsonStr)
                                if (result.isNotEmpty()) return@withContext result
                            }
                        }
                    }
                } catch (e: Exception) {
                    Log.w(TAG, "Error al obtener playlist de YouTube: ${e.message}")
                }

                // Fallback con Invidious
                val instances = listOf("inv.nadeko.net", "iv.ggtyler.dev", "yewtu.be")
                for (host in instances) {
                    try {
                        val apiUrl = "https://$host/api/v1/playlists/$encodedId"
                        val req =
                                Request.Builder()
                                        .url(apiUrl)
                                        .header("User-Agent", USER_AGENT)
                                        .build()
                        val body =
                                intentarSolicitudRaw(client, req)
                                        ?: intentarSolicitudRaw(unsafeClient, req)
                        if (body != null) {
                            val array =
                                    com.google.gson.JsonParser.parseString(body)
                                            .asJsonObject
                                            .getAsJsonArray("videos")
                            val videos = mutableListOf<YouTubeVideo>()
                            array?.forEach { el ->
                                val obj = el.asJsonObject
                                val id = obj.get("videoId")?.asString ?: ""
                                val title = obj.get("title")?.asString ?: ""
                                if (id.isNotEmpty()) videos.add(YouTubeVideo(id, title, "", "", ""))
                            }
                            if (videos.isNotEmpty()) return@withContext videos
                        }
                    } catch (e: Exception) {
                        Log.w(TAG, "Invidious fallback ($host): ${e.message}")
                    }
                }
                emptyList()
            }

    private fun analizarDatosBusqueda(
            jsonStr: String
    ): Pair<List<YouTubeVideo>, List<YouTubePlaylist>> {
        val videos = mutableListOf<YouTubeVideo>()
        val playlists = mutableListOf<YouTubePlaylist>()
        try {
            val root = gson.fromJson(jsonStr, JsonObject::class.java)
            val contents =
                    root.getAsJsonObject("contents")
                            ?.getAsJsonObject("twoColumnSearchResultsRenderer")
                            ?.getAsJsonObject("primaryContents")
                            ?.getAsJsonObject("sectionListRenderer")
                            ?.getAsJsonArray("contents")
            contents?.forEach { section ->
                section.asJsonObject
                        .getAsJsonObject("itemSectionRenderer")
                        ?.getAsJsonArray("contents")
                        ?.forEach { item ->
                            val v = item.asJsonObject.getAsJsonObject("videoRenderer")
                            val p = item.asJsonObject.getAsJsonObject("playlistRenderer")
                            if (v != null) {
                                val id = v.get("videoId")?.asString ?: ""
                                val title =
                                        v.getAsJsonObject("title")
                                                ?.getAsJsonArray("runs")
                                                ?.get(0)
                                                ?.asJsonObject
                                                ?.get("text")
                                                ?.asString
                                                ?: ""
                                val author =
                                        v.getAsJsonObject("ownerText")
                                                ?.getAsJsonArray("runs")
                                                ?.get(0)
                                                ?.asJsonObject
                                                ?.get("text")
                                                ?.asString
                                                ?: ""
                                val thumbUrl =
                                        v.getAsJsonObject("thumbnail")
                                                ?.getAsJsonArray("thumbnails")
                                                ?.last()
                                                ?.asJsonObject
                                                ?.get("url")
                                                ?.asString
                                                ?: ""
                                if (id.isNotEmpty())
                                        videos.add(YouTubeVideo(id, title, author, thumbUrl, ""))
                            } else if (p != null) {
                                val id = p.get("playlistId")?.asString ?: ""
                                val title =
                                        p.getAsJsonObject("title")?.get("simpleText")?.asString
                                                ?: ""
                                if (id.isNotEmpty())
                                        playlists.add(YouTubePlaylist(id, title, "", "", ""))
                            }
                        }
            }
        } catch (e: Exception) {}
        return videos to playlists
    }

    private fun analizarDatosLista(jsonStr: String): List<YouTubeVideo> {
        val videos = mutableListOf<YouTubeVideo>()
        try {
            val root = gson.fromJson(jsonStr, JsonObject::class.java)
            val list =
                    root.getAsJsonObject("contents")
                            ?.getAsJsonObject("twoColumnBrowseResultsRenderer")
                            ?.getAsJsonArray("tabs")
                            ?.get(0)
                            ?.asJsonObject
                            ?.getAsJsonObject("tabRenderer")
                            ?.getAsJsonObject("content")
                            ?.getAsJsonObject("sectionListRenderer")
                            ?.getAsJsonArray("contents")
                            ?.get(0)
                            ?.asJsonObject
                            ?.getAsJsonObject("itemSectionRenderer")
                            ?.getAsJsonArray("contents")
                            ?.get(0)
                            ?.asJsonObject
                            ?.getAsJsonObject("playlistVideoListRenderer")
                            ?.getAsJsonArray("contents")
            list?.forEach { item ->
                val v = item.asJsonObject.getAsJsonObject("playlistVideoRenderer")
                if (v != null) {
                    val id = v.get("videoId")?.asString ?: ""
                    val title =
                            v.getAsJsonObject("title")
                                    ?.getAsJsonArray("runs")
                                    ?.get(0)
                                    ?.asJsonObject
                                    ?.get("text")
                                    ?.asString
                                    ?: ""
                    if (id.isNotEmpty()) videos.add(YouTubeVideo(id, title, "", "", ""))
                }
            }
        } catch (e: Exception) {}
        return videos
    }
}
