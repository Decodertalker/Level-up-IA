package com.levelup.level_up

import android.content.ComponentName
import android.content.Context
import android.media.MediaMetadata
import android.media.session.MediaController
import android.media.session.MediaSessionManager
import android.media.session.PlaybackState
import android.os.SystemClock
import android.service.notification.NotificationListenerService
import org.json.JSONArray
import org.json.JSONObject

/** Ve qué suena en YouTube Music y anota lo que escuchas, saltas y repites. */
class MusicaService : NotificationListenerService() {
    private var gestor: MediaSessionManager? = null
    private var control: MediaController? = null
    private val aviso = object : MediaController.Callback() {
        override fun onMetadataChanged(metadata: MediaMetadata?) {
            Musica.metadatos(applicationContext, metadata)
        }

        override fun onPlaybackStateChanged(state: PlaybackState?) {
            Musica.reproduccion(applicationContext, state)
        }
    }
    private val sesiones = MediaSessionManager.OnActiveSessionsChangedListener { elegir(it) }

    override fun onListenerConnected() {
        try {
            val g = getSystemService(Context.MEDIA_SESSION_SERVICE) as MediaSessionManager
            gestor = g
            val yo = ComponentName(this, MusicaService::class.java)
            g.addOnActiveSessionsChangedListener(sesiones, yo)
            elegir(g.getActiveSessions(yo))
        } catch (_: Throwable) {
        }
    }

    override fun onListenerDisconnected() {
        try {
            gestor?.removeOnActiveSessionsChangedListener(sesiones)
            control?.unregisterCallback(aviso)
        } catch (_: Throwable) {
        }
        control = null
    }

    private fun elegir(lista: List<MediaController>?) {
        val c = lista?.firstOrNull { it.packageName == Musica.YTM }
            ?: lista?.firstOrNull { it.playbackState?.state == PlaybackState.STATE_PLAYING }
            ?: lista?.firstOrNull()
        if (c?.sessionToken == control?.sessionToken) return
        control?.unregisterCallback(aviso)
        control = c
        if (c != null) {
            c.registerCallback(aviso)
            Musica.reproduccion(applicationContext, c.playbackState)
            Musica.metadatos(applicationContext, c.metadata)
        }
    }
}

object Musica {
    const val YTM = "com.google.android.apps.youtube.music"
    private const val PREFS = "levelup_musica"

    private var clave = ""
    private var titulo = ""
    private var artista = ""
    private var duracion = 0L
    private var acumulado = 0L
    private var desde = 0L
    private var ultimaPos = 0L
    private var sonando = false

    private fun datos(c: Context) = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    @Synchronized
    fun metadatos(c: Context, m: MediaMetadata?) {
        if (m == null) return
        val t = m.getString(MediaMetadata.METADATA_KEY_TITLE) ?: return
        val a = m.getString(MediaMetadata.METADATA_KEY_ARTIST)
            ?: m.getString(MediaMetadata.METADATA_KEY_ALBUM_ARTIST) ?: ""
        val d = m.getLong(MediaMetadata.METADATA_KEY_DURATION)
        val k = "$t|$a"
        if (k == clave) {
            if (d > 0) duracion = d
            return
        }
        cerrar(c, false)
        clave = k
        titulo = t
        artista = a
        duracion = d
        acumulado = 0
        ultimaPos = 0
        desde = if (sonando) SystemClock.elapsedRealtime() else 0
        publicar(c)
    }

    @Synchronized
    fun reproduccion(c: Context, s: PlaybackState?) {
        val ahora = SystemClock.elapsedRealtime()
        val suena = s?.state == PlaybackState.STATE_PLAYING
        if (suena && !sonando) desde = ahora
        if (!suena && sonando && desde > 0) {
            acumulado += ahora - desde
            desde = 0
        }
        val pos = s?.position ?: 0L
        // Volvió al inicio tras casi terminar: la repetiste.
        if (suena && clave.isNotEmpty() && duracion > 0 && ultimaPos > duracion * 0.8 && pos < 5000) {
            cerrar(c, true)
            acumulado = 0
            desde = ahora
        }
        ultimaPos = pos
        sonando = suena
        publicar(c)
    }

    private fun cerrar(c: Context, repite: Boolean) {
        if (clave.isEmpty()) return
        val total = acumulado + (if (desde > 0) SystemClock.elapsedRealtime() - desde else 0L)
        if (total < 3000) return
        val ev = when {
            repite -> "repite"
            duracion > 0 && total < duracion * 0.35 -> "salto"
            duracion <= 0 && total < 30000 -> "salto"
            else -> "completa"
        }
        val log = JSONArray(datos(c).getString("log", "[]") ?: "[]")
        log.put(
            JSONObject().put("t", titulo).put("a", artista).put("ms", total)
                .put("ev", ev).put("ts", System.currentTimeMillis())
        )
        val recorte = JSONArray()
        for (i in maxOf(0, log.length() - 400) until log.length()) recorte.put(log.get(i))
        datos(c).edit().putString("log", recorte.toString()).apply()
    }

    private fun publicar(c: Context) {
        val json = JSONObject().put("t", titulo).put("a", artista).put("p", sonando).toString()
        datos(c).edit().putString("actual", json).apply()
        try {
            Reloj.enviar(c, null, "/levelup/musica", json)
        } catch (_: Throwable) {
        }
    }

    fun actualJson(c: Context): String = datos(c).getString("actual", "{}") ?: "{}"

    fun log(c: Context): String = datos(c).getString("log", "[]") ?: "[]"

    /** Resumen corto de tus gustos para que la IA lo use. */
    fun resumen(c: Context): String {
        val log = try { JSONArray(log(c)) } catch (_: Exception) { return "" }
        if (log.length() == 0) return ""
        val completas = HashMap<String, Int>()
        val saltos = HashMap<String, Int>()
        val repites = HashMap<String, Int>()
        for (i in 0 until log.length()) {
            val e = log.getJSONObject(i)
            val a = e.optString("a").ifEmpty { e.optString("t") }
            when (e.optString("ev")) {
                "salto" -> saltos[a] = (saltos[a] ?: 0) + 1
                "repite" -> repites[a] = (repites[a] ?: 0) + 1
                else -> completas[a] = (completas[a] ?: 0) + 1
            }
        }
        fun top(m: Map<String, Int>) =
            m.entries.sortedByDescending { it.value }.take(5).joinToString(", ") { "${it.key} (${it.value})" }
        val sb = StringBuilder("Música en YouTube Music (registro reciente):\n")
        if (completas.isNotEmpty()) sb.append("- Escucha completo: ${top(completas)}\n")
        if (repites.isNotEmpty()) sb.append("- Repite: ${top(repites)}\n")
        if (saltos.isNotEmpty()) sb.append("- Suele saltar: ${top(saltos)}\n")
        val ultimas = (maxOf(0, log.length() - 8) until log.length()).joinToString("; ") {
            val e = log.getJSONObject(it)
            "${e.optString("t")} - ${e.optString("a")}"
        }
        sb.append("- Últimas canciones: $ultimas")
        return sb.toString()
    }
}
