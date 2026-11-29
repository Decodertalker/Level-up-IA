package com.levelup.level_up

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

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

    fun mostrar(context: Context, aviso: JSONObject) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.createNotificationChannel(
            NotificationChannel(CANAL, "Coach", NotificationManager.IMPORTANCE_DEFAULT)
        )
        val abrir = context.packageManager.getLaunchIntentForPackage(context.packageName)
        val toque = PendingIntent.getActivity(
            context, 0, abrir, PendingIntent.FLAG_IMMUTABLE
        )
        val texto = aviso.getString("texto")
        val notificacion = Notification.Builder(context, CANAL)
            .setSmallIcon(context.applicationInfo.icon)
            .setContentTitle("Level Up")
            .setContentText(texto)
            .setStyle(Notification.BigTextStyle().bigText(texto))
            .setContentIntent(toque)
            .setAutoCancel(true)
            .build()
        manager.notify(aviso.getInt("id"), notificacion)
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

class InicioReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        Avisos.programarTodos(context)
    }
}
