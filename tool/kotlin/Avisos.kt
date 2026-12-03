package com.levelup.level_up

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.RemoteInput
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

object Avisos {
    private const val PREFS = "levelup_avisos"
    private const val CANAL = "coach"

    fun guardar(context: Context, json: String) {
        lista(context).forEach { alarmas(context).cancel(pendiente(context, it.getInt("id"))) }
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putString("lista", json).apply()
        programarTodos(context)
    }

    fun lista(context: Context): List<JSONObject> {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString("lista", "[]") ?: "[]"
        val array = JSONArray(raw)
        return (0 until array.length()).map { array.getJSONObject(it) }
    }

    private fun alarmas(context: Context) =
        context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    private fun pendiente(context: Context, id: Int): PendingIntent =
        PendingIntent.getBroadcast(
            context, id,
            Intent(context, AvisoReceiver::class.java).putExtra("id", id),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

    fun programarTodos(context: Context) {
        lista(context).forEach { programar(context, it) }
    }

    /** Programa la siguiente vez que toca el aviso. */
    fun programar(context: Context, aviso: JSONObject) {
        val dias = aviso.getJSONArray("dias")
        val validos = (0 until dias.length()).map { dias.getInt(it) }.toSet()
        val fecha = Calendar.getInstance()
        fecha.set(Calendar.HOUR_OF_DAY, aviso.getInt("hora"))
        fecha.set(Calendar.MINUTE, aviso.getInt("minuto"))
        fecha.set(Calendar.SECOND, 0)
        repeat(8) {
            // 1 = lunes ... 7 = domingo
            val dia = (fecha.get(Calendar.DAY_OF_WEEK) + 5) % 7 + 1
            if (fecha.timeInMillis > System.currentTimeMillis() + 30000 && dia in validos) {
                alarmas(context).setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP, fecha.timeInMillis,
                    pendiente(context, aviso.getInt("id"))
                )
                return
            }
            fecha.add(Calendar.DAY_OF_YEAR, 1)
        }
    }

    private fun datos(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun hoy() = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

    fun hechos(context: Context, json: String) {
        datos(context).edit().putString("hechos", json).apply()
    }

    private fun yaRespondido(context: Context, id: Int): Boolean {
        val o = JSONObject(datos(context).getString("hechos", "{}") ?: "{}")
        if (o.optString("fecha") != hoy()) return false
        val ids = o.optJSONArray("ids") ?: return false
        return (0 until ids.length()).any { ids.getInt(it) == id }
    }

    @Synchronized
    fun responder(context: Context, id: Int, fecha: String, accion: String, texto: String) {
        val cola = JSONArray(datos(context).getString("respuestas", "[]") ?: "[]")
        cola.put(
            JSONObject().put("id", id).put("fecha", fecha)
                .put("accion", accion).put("texto", texto)
        )
        datos(context).edit().putString("respuestas", cola.toString()).apply()
    }

    @Synchronized
    fun tomarRespuestas(context: Context): String {
        val cola = datos(context).getString("respuestas", "[]") ?: "[]"
        datos(context).edit().remove("respuestas").apply()
        return cola
    }

    fun probar(context: Context) {
        mostrar(
            context,
            JSONObject().put("id", 99).put("texto", "Prueba: escribe una respuesta."),
            forzar = true
        )
    }

    private fun gestor(context: Context): NotificationManager {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.createNotificationChannel(
            NotificationChannel(CANAL, "Coach", NotificationManager.IMPORTANCE_HIGH)
        )
        return manager
    }

    /** Botón de la notificación; si pide texto, permite escribir allí mismo. */
    private fun boton(
        context: Context, id: Int, indice: Int, titulo: String, escribir: Boolean
    ): Notification.Action {
        val intent = Intent(context, RespuestaReceiver::class.java)
            .putExtra("id", id).putExtra("accion", titulo).putExtra("fecha", hoy())
        val cambio = if (escribir && android.os.Build.VERSION.SDK_INT >= 31) {
            PendingIntent.FLAG_MUTABLE
        } else if (escribir) {
            0
        } else {
            PendingIntent.FLAG_IMMUTABLE
        }
        val pendiente = PendingIntent.getBroadcast(
            context, 1000 + id * 10 + indice, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or cambio
        )
        val accion = Notification.Action.Builder(null as Icon?, titulo, pendiente)
        if (escribir) {
            accion.addRemoteInput(RemoteInput.Builder("texto").setLabel("Tu respuesta").build())
        }
        return accion.build()
    }

    fun confirmar(context: Context, id: Int) {
        gestor(context).notify(
            id,
            Notification.Builder(context, CANAL)
                .setSmallIcon(context.applicationInfo.icon)
                .setContentTitle("Level Up")
                .setContentText("Anotado. Abre la app para ver tu avance.")
                .setOnlyAlertOnce(true)
                .setTimeoutAfter(5000)
                .setAutoCancel(true)
                .build()
        )
    }

    fun mostrar(context: Context, aviso: JSONObject, forzar: Boolean = false) {
        val id = aviso.getInt("id")
        if (!forzar && yaRespondido(context, id)) return
        val manager = gestor(context)
        // Nombre del botón y si abre un cuadro para escribir.
        val opciones = when (id) {
            1 -> listOf("Bien" to false, "Cansado" to false, "Contar" to true)
            2, 3, 4 -> listOf("Responder" to true, "Omitir" to false)
            5 -> listOf("Voy" to false, "No puedo" to false)
            else -> listOf("Responder" to true)
        }
        val abrir = context.packageManager.getLaunchIntentForPackage(context.packageName)
        val toque = PendingIntent.getActivity(
            context, 0, abrir, PendingIntent.FLAG_IMMUTABLE
        )
        val texto = aviso.getString("texto")
        val constructor = Notification.Builder(context, CANAL)
            .setSmallIcon(context.applicationInfo.icon)
            .setContentTitle("Level Up")
            .setContentText(texto)
            .setStyle(Notification.BigTextStyle().bigText(texto))
            .setContentIntent(toque)
            .setAutoCancel(true)
        opciones.forEachIndexed { i, (titulo, escribir) ->
            constructor.addAction(boton(context, id, i, titulo, escribir))
        }
        manager.notify(id, constructor.build())
    }
}

class AvisoReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra("id", -1)
        val aviso = Avisos.lista(context).firstOrNull { it.getInt("id") == id } ?: return
        Avisos.mostrar(context, aviso)
        Avisos.programar(context, aviso)
    }
}

class RespuestaReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra("id", -1)
        if (id < 0) return
        val texto = RemoteInput.getResultsFromIntent(intent)
            ?.getCharSequence("texto")?.toString() ?: ""
        Avisos.responder(
            context, id, intent.getStringExtra("fecha") ?: "",
            intent.getStringExtra("accion") ?: "", texto
        )
        Avisos.confirmar(context, id)
    }
}

class InicioReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        Avisos.programarTodos(context)
    }
}
