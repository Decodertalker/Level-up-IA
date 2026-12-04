package com.levelup.level_up

import android.content.Context
import android.media.AudioManager
import android.speech.tts.TextToSpeech
import android.view.KeyEvent
import com.google.android.gms.wearable.MessageEvent
import com.google.android.gms.wearable.Wearable
import com.google.android.gms.wearable.WearableListenerService
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** Recibe los mensajes del reloj aunque la app esté cerrada. */
class WearService : WearableListenerService() {
    override fun onMessageReceived(ev: MessageEvent) {
        if (ev.path != "/levelup/cmd") return
        val texto = String(ev.data, Charsets.UTF_8)
        val origen = ev.sourceNodeId
        val contexto = applicationContext
        Thread {
            try {
                Reloj.manejar(contexto, texto, origen)
            } catch (_: Throwable) {
            }
        }.start()
    }
}

/** Lado del teléfono de la conexión con el reloj. */
object Reloj {
    private const val PREFS = "levelup_reloj"
    private var tts: TextToSpeech? = null

    private fun datos(c: Context) = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    private fun hoy() = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

    private fun estado(c: Context): JSONObject =
        try { JSONObject(datos(c).getString("estado", "{}") ?: "{}") } catch (_: Exception) { JSONObject() }

    fun enviar(c: Context, origen: String?, ruta: String, json: String) {
        val bytes = json.toByteArray(Charsets.UTF_8)
        val cliente = Wearable.getMessageClient(c)
        if (origen != null) {
            cliente.sendMessage(origen, ruta, bytes)
            return
        }
        Wearable.getNodeClient(c).connectedNodes.addOnSuccessListener { nodos ->
            nodos.forEach { cliente.sendMessage(it.id, ruta, bytes) }
        }
    }

    /** La app guarda el estado del día y se lo manda al reloj. */
    fun sincronizar(c: Context, json: String) {
        val o = JSONObject(json)
        val ctx = o.optString("ctx", "")
        o.remove("ctx")
        datos(c).edit().putString("estado", o.toString()).putString("ctx", ctx).apply()
        enviar(c, null, "/levelup/estado", o.toString())
    }

    @Synchronized
    fun tomarEventos(c: Context): String {
        val cola = datos(c).getString("eventos", "[]") ?: "[]"
        datos(c).edit().remove("eventos").apply()
        return cola
    }

    @Synchronized
    private fun agregarEvento(c: Context, ej: Int, n: Int) {
        val cola = JSONArray(datos(c).getString("eventos", "[]") ?: "[]")
        cola.put(JSONObject().put("ej", ej).put("n", n).put("fecha", hoy()))
        datos(c).edit().putString("eventos", cola.toString()).apply()
    }

    /** Marca series hechas en el estado guardado. Devuelve cuántas marcó. */
    private fun marcar(c: Context, completo: Boolean): Int {
        val est = estado(c)
        if (est.optString("fecha") != hoy()) return 0
        val lista = est.optJSONArray("ej") ?: return 0
        for (i in 0 until lista.length()) {
            val e = lista.getJSONObject(i)
            val faltan = e.getInt("s") - e.getInt("h")
            if (faltan > 0) {
                val n = if (completo) faltan else 1
                e.put("h", e.getInt("h") + n)
                datos(c).edit().putString("estado", est.toString()).apply()
                agregarEvento(c, i, n)
                return n
            }
        }
        return 0
    }

    /** Lo que toca ahora, en una frase. */
    private fun siguiente(c: Context): String {
        val est = estado(c)
        if (est.optString("fecha") != hoy()) return "Abre la app en el teléfono para generar el plan de hoy."
        val lista = est.optJSONArray("ej")
        if (lista == null || lista.length() == 0) return "Hoy no hay rutina. Descansa."
        for (i in 0 until lista.length()) {
            val e = lista.getJSONObject(i)
            if (e.getInt("h") < e.getInt("s")) {
                return "Sigue ${e.getString("n")}, serie ${e.getInt("h") + 1} de ${e.getInt("s")}, ${e.getString("r")} repeticiones."
            }
        }
        return "Terminaste toda la rutina. Buen trabajo."
    }

    fun musica(c: Context, accion: String) {
        val audio = c.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        when (accion) {
            "vol+" -> audio.adjustStreamVolume(AudioManager.STREAM_MUSIC, AudioManager.ADJUST_RAISE, 0)
            "vol-" -> audio.adjustStreamVolume(AudioManager.STREAM_MUSIC, AudioManager.ADJUST_LOWER, 0)
            else -> {
                val tecla = when (accion) {
                    "anterior" -> KeyEvent.KEYCODE_MEDIA_PREVIOUS
                    "siguiente" -> KeyEvent.KEYCODE_MEDIA_NEXT
                    else -> KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE
                }
                audio.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_DOWN, tecla))
                audio.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_UP, tecla))
            }
        }
    }

    fun manejar(c: Context, texto: String, origen: String) {
        val o = JSONObject(texto)
        when (o.optString("t")) {
            "estado" -> enviar(c, origen, "/levelup/estado", estado(c).toString())
            "serie" -> {
                marcar(c, false)
                enviar(c, origen, "/levelup/estado", estado(c).toString())
            }
            "ejercicio" -> {
                marcar(c, true)
                enviar(c, origen, "/levelup/estado", estado(c).toString())
            }
            "musica" -> musica(c, o.optString("a"))
            "musica_estado" -> enviar(c, origen, "/levelup/musica", Musica.actualJson(c))
            "consulta" -> {
                Avisos.responder(
                    c, o.getInt("id"), o.optString("fecha"),
                    o.optString("accion"), o.optString("texto")
                )
                val est = estado(c)
                est.remove("ask")
                datos(c).edit().putString("estado", est.toString()).apply()
                enviar(c, origen, "/levelup/estado", est.toString())
            }
            "voz" -> voz(c, o.optString("texto"), origen)
        }
    }

    private fun voz(c: Context, dicho: String, origen: String) {
        val t = dicho.lowercase(Locale("es"))
        val respuesta: String
        when {
            Regex("qué suena|que suena|qué canción es|que cancion es|qué canción suena").containsMatchIn(t) -> {
                val m = try { JSONObject(Musica.actualJson(c)) } catch (_: Exception) { JSONObject() }
                respuesta = if (m.optString("t").isEmpty()) "No detecto música sonando."
                else "Suena ${m.optString("t")}, de ${m.optString("a")}."
            }
            Regex("canci|músic|music|pausa|reproduc|volumen").containsMatchIn(t) -> {
                val a = when {
                    t.contains("siguiente") || t.contains("próxima") || t.contains("salta") -> "siguiente"
                    t.contains("anterior") -> "anterior"
                    t.contains("sube") -> "vol+"
                    t.contains("baja") -> "vol-"
                    else -> "play"
                }
                musica(c, a)
                respuesta = "Listo."
            }
            Regex("terminé|termine|acabé|acabe|listo|hecho|completé|complete").containsMatchIn(t) -> {
                val serie = t.contains("serie")
                val n = marcar(c, !serie)
                enviar(c, origen, "/levelup/estado", estado(c).toString())
                respuesta = if (n == 0) siguiente(c) else "Anotado. " + siguiente(c)
            }
            Regex("qué sigue|que sigue|siguiente|qué toca|que toca|ahora qué").containsMatchIn(t) ->
                respuesta = siguiente(c)
            else -> respuesta = preguntarIa(c, dicho)
        }
        enviar(c, origen, "/levelup/respuesta", JSONObject().put("texto", respuesta).toString())
        hablar(c, respuesta)
    }

    private val modelos = listOf("gemini-3.8-flash", "gemini-3.6-flash", "gemini-3.5-flash-lite")

    private fun preguntarIa(c: Context, pregunta: String): String {
        val clave = c.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .getString("flutter.ia_clave", null)
            ?: return "Primero activa la IA en la app del teléfono."
        val ctx = datos(c).getString("ctx", "") ?: ""
        val sistema = "Eres el Coach de la app Level Up, un entrenador personal. Hablas en español, " +
            "enérgico y respetuoso. Tu respuesta se lee en un reloj y se dice en voz alta: máximo 2 frases cortas, " +
            "sin asteriscos ni listas. No diagnosticas ni recetas medicamentos. Ante dolor en el pecho, falta de aire, " +
            "desmayo o golpe en la cabeza, indica buscar atención médica y no entrenar. " +
            "Usa alimentos comunes en Nicaragua. No inventes datos.\n$ctx"
        val cuerpo = JSONObject()
            .put("systemInstruction", JSONObject().put("parts", JSONArray().put(JSONObject().put("text", sistema))))
            .put("contents", JSONArray().put(JSONObject().put("role", "user")
                .put("parts", JSONArray().put(JSONObject().put("text", pregunta)))))
            .toString()
        var problema = "El Coach no respondió. Intenta otra vez."
        for (modelo in modelos) {
            try {
                val con = URL("https://generativelanguage.googleapis.com/v1beta/models/$modelo:generateContent")
                    .openConnection() as HttpURLConnection
                con.requestMethod = "POST"
                con.connectTimeout = 15000
                con.readTimeout = 40000
                con.doOutput = true
                con.setRequestProperty("Content-Type", "application/json")
                con.setRequestProperty("x-goog-api-key", clave)
                con.outputStream.use { it.write(cuerpo.toByteArray(Charsets.UTF_8)) }
                if (con.responseCode == 200) {
                    val txt = con.inputStream.bufferedReader().use { it.readText() }
                    val partes = JSONObject(txt).getJSONArray("candidates").getJSONObject(0)
                        .getJSONObject("content").getJSONArray("parts")
                    val sb = StringBuilder()
                    for (i in 0 until partes.length()) sb.append(partes.getJSONObject(i).optString("text"))
                    val r = sb.toString().replace("*", "").trim()
                    if (r.isNotEmpty()) return r
                } else if (con.responseCode == 429) {
                    problema = "Llegaste al límite gratuito de la IA. Intenta más tarde."
                }
                con.disconnect()
            } catch (_: Exception) {
                problema = "Sin conexión a Internet en el teléfono."
            }
        }
        return problema
    }

    private fun hablar(c: Context, texto: String) {
        val app = c.applicationContext
        tts?.shutdown()
        tts = TextToSpeech(app) { estado ->
            if (estado == TextToSpeech.SUCCESS) {
                tts?.language = Locale("es")
                tts?.setPitch(0.8f)
                tts?.speak(texto, TextToSpeech.QUEUE_FLUSH, null, "coach")
            }
        }
    }
}
