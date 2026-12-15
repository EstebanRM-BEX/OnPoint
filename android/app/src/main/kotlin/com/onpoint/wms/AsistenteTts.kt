package com.onpoint.wms

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

/**
 * Lectura en voz alta del asistente OnPoint (canal `onpoint/asistente_tts`).
 *
 * Reemplaza a flutter_tts: ese plugin respondía dos veces la misma llamada
 * cuando el motor de Google se desconectaba y reconectaba, y Android cerraba
 * la app ("Reply already submitted"). Aquí cada llamada responde una sola vez
 * y de inmediato; si el motor se cae se crea de nuevo y se lee solo el último
 * texto pendiente.
 */
class AsistenteTts(context: Context) : MethodChannel.MethodCallHandler {
    private val appContext = context.applicationContext
    private val main = Handler(Looper.getMainLooper())

    private var tts: TextToSpeech? = null
    private var generacion = 0
    private var listo = false
    private var pendiente: String? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "speak" -> {
                    val texto = call.argument<String>("text").orEmpty()
                    if (texto.isNotBlank()) hablar(texto)
                    result.success(true)
                }
                "stop" -> {
                    pendiente = null
                    if (listo) tts?.stop()
                    result.success(true)
                }
                "shutdown" -> {
                    liberar()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("TTS", e.message, null)
        }
    }

    private fun hablar(texto: String) {
        if (listo && decir(texto)) return
        // Motor sin iniciar o desconectado: se recrea y se lee al quedar listo.
        if (listo) liberar()
        pendiente = texto
        asegurar()
    }

    private fun asegurar() {
        if (tts != null) return
        val gen = ++generacion
        tts = TextToSpeech(appContext) { status ->
            main.post {
                if (gen != generacion) return@post // instancia vieja, ya liberada
                if (status == TextToSpeech.SUCCESS) {
                    listo = true
                    configurarIdioma()
                    pendiente?.let { decir(it) }
                } else {
                    liberar()
                }
                pendiente = null
            }
        }
    }

    private fun decir(texto: String): Boolean = try {
        tts?.speak(texto, TextToSpeech.QUEUE_FLUSH, null, "asistente") == TextToSpeech.SUCCESS
    } catch (_: Exception) {
        false
    }

    private fun configurarIdioma() {
        val t = tts ?: return
        for (tag in listOf("es-CO", "es-US", "es-MX", "es-ES")) {
            val locale = Locale.forLanguageTag(tag)
            val disponible = try {
                t.isLanguageAvailable(locale)
            } catch (_: Exception) {
                TextToSpeech.LANG_NOT_SUPPORTED
            }
            if (disponible >= TextToSpeech.LANG_AVAILABLE) {
                t.language = locale
                break
            }
        }
    }

    fun liberar() {
        generacion++
        try {
            tts?.stop()
            tts?.shutdown()
        } catch (_: Exception) {
        }
        tts = null
        listo = false
    }
}
