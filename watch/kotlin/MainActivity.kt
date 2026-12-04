package com.levelup.level_up

import android.content.Context
import android.content.Intent
import android.speech.RecognizerIntent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var vozPendiente: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val canal = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "levelup/reloj")
        Puente.canal = canal
        canal.setMethodCallHandler { call, result ->
            when (call.method) {
                "enviar" -> Puente.enviar(applicationContext, call.arguments as? String ?: "{}") {
                    result.success(it)
                }
                "ultimo" -> result.success(
                    applicationContext.getSharedPreferences(Puente.PREFS, Context.MODE_PRIVATE)
                        .getString("estado", null)
                )
                "voz" -> {
                    vozPendiente?.success(null)
                    vozPendiente = result
                    try {
                        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                            .putExtra(
                                RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                                RecognizerIntent.LANGUAGE_MODEL_FREE_FORM
                            )
                            .putExtra(RecognizerIntent.EXTRA_LANGUAGE, "es-419")
                            .putExtra(RecognizerIntent.EXTRA_PROMPT, "Habla con el Coach")
                        startActivityForResult(intent, 77)
                    } catch (e: Exception) {
                        vozPendiente = null
                        result.error("sin_voz", "Este reloj no tiene dictado por voz", null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == 77) {
            val texto = if (resultCode == RESULT_OK)
                data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)?.firstOrNull()
            else null
            vozPendiente?.success(texto)
            vozPendiente = null
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }
}
