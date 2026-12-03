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
