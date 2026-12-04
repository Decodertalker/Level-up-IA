package com.levelup.level_up

import android.content.Context
import android.os.Handler
import android.os.Looper
import com.google.android.gms.wearable.MessageEvent
import com.google.android.gms.wearable.Wearable
import com.google.android.gms.wearable.WearableListenerService
import io.flutter.plugin.common.MethodChannel

/** Puente entre la parte nativa del reloj y la pantalla (Flutter). */
object Puente {
    const val PREFS = "levelup_reloj"
    var canal: MethodChannel? = null
    private val principal = Handler(Looper.getMainLooper())

    fun alDart(metodo: String, dato: String) {
        principal.post { canal?.invokeMethod(metodo, dato) }
    }

    /** Manda una orden al teléfono. Avisa si hay teléfono conectado. */
    fun enviar(c: Context, json: String, fin: (Boolean) -> Unit) {
        val bytes = json.toByteArray(Charsets.UTF_8)
        val cliente = Wearable.getMessageClient(c)
        Wearable.getNodeClient(c).connectedNodes
            .addOnSuccessListener { nodos ->
                nodos.forEach { cliente.sendMessage(it.id, "/levelup/cmd", bytes) }
                principal.post { fin(nodos.isNotEmpty()) }
            }
            .addOnFailureListener { principal.post { fin(false) } }
    }
}

/** Recibe lo que manda el teléfono. */
class RelojService : WearableListenerService() {
    override fun onMessageReceived(ev: MessageEvent) {
        val texto = String(ev.data, Charsets.UTF_8)
        when (ev.path) {
            "/levelup/estado" -> {
                applicationContext.getSharedPreferences(Puente.PREFS, Context.MODE_PRIVATE)
                    .edit().putString("estado", texto).apply()
                Puente.alDart("estado", texto)
            }
            "/levelup/respuesta" -> Puente.alDart("respuesta", texto)
            "/levelup/musica" -> Puente.alDart("musica", texto)
        }
    }
}
