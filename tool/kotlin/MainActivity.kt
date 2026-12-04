package com.levelup.level_up

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioManager
import android.os.Build
import android.view.KeyEvent
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "levelup/avisos")
            .setMethodCallHandler { call, result ->
                val data = call.arguments as? String ?: ""
                when (call.method) {
                    "programar" -> {
                        pedirPermiso()
                        Avisos.guardar(applicationContext, data)
                        result.success(null)
                    }
                    "hechos" -> {
                        Avisos.hechos(applicationContext, data)
                        result.success(null)
                    }
                    "respuestas" -> result.success(Avisos.tomarRespuestas(applicationContext))
                    "probar" -> {
                        pedirPermiso()
                        Avisos.probar(applicationContext)
                        result.success(null)
                    }
                    "musicaActual" -> result.success(Musica.actualJson(applicationContext))
                    "musicaLog" -> result.success(Musica.log(applicationContext))
                    "musicaResumen" -> result.success(Musica.resumen(applicationContext))
                    "accesoMusica" -> {
                        val lista = android.provider.Settings.Secure.getString(
                            contentResolver, "enabled_notification_listeners") ?: ""
                        result.success(lista.contains(packageName))
                    }
                    "abrirAcceso" -> {
                        try {
                            startActivity(android.content.Intent(
                                android.provider.Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
                        } catch (_: Exception) {}
                        result.success(null)
                    }
                    "abrirAjustesApp" -> {
                        try {
                            startActivity(android.content.Intent(
                                android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                android.net.Uri.parse("package:$packageName")))
                        } catch (_: Exception) {}
                        result.success(null)
                    }
                    "abrir" -> {
                        try {
                            startActivity(android.content.Intent(
                                android.content.Intent.ACTION_VIEW, android.net.Uri.parse(data)))
                        } catch (_: Exception) {}
                        result.success(null)
                    }
                    "reloj" -> {
                        try { Reloj.sincronizar(applicationContext, data) } catch (_: Throwable) {}
                        result.success(null)
                    }
                    "eventos" -> result.success(Reloj.tomarEventos(applicationContext))
                    "musica" -> {
                        musica(data)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun pedirPermiso() {
        if (Build.VERSION.SDK_INT >= 33 &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 41)
        }
    }

    /** Envía el botón multimedia a la app que esté reproduciendo. */
    private fun musica(accion: String) {
        val tecla = when (accion) {
            "anterior" -> KeyEvent.KEYCODE_MEDIA_PREVIOUS
            "siguiente" -> KeyEvent.KEYCODE_MEDIA_NEXT
            else -> KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE
        }
        val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        audio.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_DOWN, tecla))
        audio.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_UP, tecla))
    }
}
