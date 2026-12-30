package com.coiny.coiny

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.os.Build
import android.speech.tts.TextToSpeech
import android.speech.tts.Voice
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale
import java.util.UUID
import kotlin.math.PI
import kotlin.math.exp
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin

class MainActivity : FlutterActivity(), TextToSpeech.OnInitListener {
    private var textToSpeech: TextToSpeech? = null
    private var ttsReady: Boolean = false
    private var activeTrack: AudioTrack? = null
    private val sampleRate = 22050
    private val baseClickSamples: DoubleArray by lazy { generateSoftClickSamples() }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        textToSpeech = TextToSpeech(applicationContext, this)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "coiny/storage"
        ).setMethodCallHandler { call, result ->
            val prefs = getSharedPreferences("coiny_accessibility", Context.MODE_PRIVATE)
            when (call.method) {
                "loadAll" -> {
                    result.success(prefs.getString("profiles_json", null))
                }
                "saveAll" -> {
                    val json = call.argument<String>("json")
                    if (json == null) {
                        prefs.edit().remove("profiles_json").apply()
                    } else {
                        prefs.edit().putString("profiles_json", json).apply()
                    }
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "coiny/speech"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getVoices" -> {
                    result.success(collectAvailableVoices())
                }
                "speak" -> {
                    val text = call.argument<String>("text") ?: ""
                    val languageTag = call.argument<String>("languageTag") ?: "en-US"
                    val voiceName = call.argument<String>("voiceName")
                    val speechRate = (call.argument<Double>("speechRate") ?: 1.0).toFloat()
                    result.success(speakText(text, languageTag, voiceName, speechRate))
                }
                "stop" -> {
                    textToSpeech?.stop()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "coiny/sound"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "playClick" -> {
                    val volume = (call.argument<Double>("volume") ?: 0.65).coerceIn(0.0, 1.0)
                    playSoftClick(volume)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onInit(status: Int) {
        ttsReady = status == TextToSpeech.SUCCESS
    }

    private fun collectAvailableVoices(): List<Map<String, String>> {
        val tts = textToSpeech
        if (!ttsReady || tts == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.LOLLIPOP) {
            return emptyList()
        }
        val voices = try {
            tts.voices ?: emptySet()
        } catch (_: Exception) {
            emptySet()
        }
        return voices
            .filter { voice ->
                val lang = voice.locale.language.lowercase(Locale.ROOT)
                lang == "en" || lang == "ta"
            }
            .sortedWith(compareBy<Voice>({ it.locale.toLanguageTag() }, { it.name }))
            .map { voice ->
                val tag = voice.locale.toLanguageTag()
                val label = "${voice.locale.displayName} (${voice.name})"
                mapOf(
                    "name" to voice.name,
                    "locale" to tag,
                    "displayLabel" to label
                )
            }
    }

    private fun speakText(
        text: String,
        languageTag: String,
        preferredVoiceName: String?,
        speechRate: Float
    ): Map<String, Any> {
        val tts = textToSpeech
        if (!ttsReady || tts == null || text.isBlank()) {
            return mapOf(
                "spoken" to false,
                "usedFallback" to false,
                "reason" to "engine_unavailable"
            )
        }

        tts.stop()
        val targetLocale = Locale.forLanguageTag(languageTag)
        val targetLangPrefix = targetLocale.language.lowercase(Locale.ROOT)
        var usedFallback = false

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            val matchingVoices = try {
                (tts.voices ?: emptySet()).filter {
                    it.locale.language.lowercase(Locale.ROOT) == targetLangPrefix
                }
            } catch (_: Exception) {
                emptyList()
            }

            val exactVoice = preferredVoiceName?.let { preferred ->
                matchingVoices.firstOrNull { it.name == preferred }
            }

            if (exactVoice != null) {
                tts.voice = exactVoice
            } else if (matchingVoices.isNotEmpty()) {
                if (!preferredVoiceName.isNullOrBlank()) {
                    usedFallback = true
                }
                val preferredLocal = matchingVoices.firstOrNull { !it.isNetworkConnectionRequired }
                    ?: matchingVoices.first()
                tts.voice = preferredLocal
            } else {
                val availability = tts.isLanguageAvailable(targetLocale)
                if (availability < TextToSpeech.LANG_AVAILABLE) {
                    return mapOf(
                        "spoken" to false,
                        "usedFallback" to false,
                        "reason" to "no_voice_for_language"
                    )
                }
                tts.language = targetLocale
                if (!preferredVoiceName.isNullOrBlank()) {
                    usedFallback = true
                }
            }
        } else {
            val availability = tts.isLanguageAvailable(targetLocale)
            if (availability < TextToSpeech.LANG_AVAILABLE) {
                return mapOf(
                    "spoken" to false,
                    "usedFallback" to false,
                    "reason" to "no_voice_for_language"
                )
            }
            tts.language = targetLocale
        }

        tts.setSpeechRate(speechRate.coerceIn(0.4f, 1.8f))
        val utteranceId = UUID.randomUUID().toString()
        val code = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            tts.speak(text, TextToSpeech.QUEUE_FLUSH, null, utteranceId)
        } else {
            @Suppress("DEPRECATION")
            tts.speak(text, TextToSpeech.QUEUE_FLUSH, null)
        }

        return mapOf(
            "spoken" to (code == TextToSpeech.SUCCESS),
            "usedFallback" to usedFallback,
            "reason" to if (code == TextToSpeech.SUCCESS) "ok" else "speak_failed"
        )
    }

    private fun generateSoftClickSamples(): DoubleArray {
        val count = (sampleRate * 0.065).toInt()
        val samples = DoubleArray(count)
        for (i in 0 until count) {
            val t = i.toDouble() / sampleRate
            val tone = 0.55 * sin(2.0 * PI * 523.25 * t) +
                0.30 * sin(2.0 * PI * 783.99 * t)
            val env = sin(PI * i.toDouble() / count).pow(1.6) * exp(-t / 0.028)
            samples[i] = max(-1.0, min(1.0, tone * env))
        }
        return samples
    }

    private fun playSoftClick(volume: Double) {
        if (volume <= 0.01) return
        try {
            activeTrack?.let { prev ->
                try {
                    prev.stop()
                } catch (_: Exception) {
                }
                prev.release()
            }
            activeTrack = null

            val pcm = ShortArray(baseClickSamples.size) { i ->
                (baseClickSamples[i] * 16000.0 * volume).toInt()
                    .coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt())
                    .toShort()
            }
            val bufferBytes = pcm.size * 2
            val track = AudioTrack.Builder()
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                )
                .setAudioFormat(
                    AudioFormat.Builder()
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setSampleRate(sampleRate)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                        .build()
                )
                .setBufferSizeInBytes(bufferBytes)
                .setTransferMode(AudioTrack.MODE_STATIC)
                .build()
            track.write(pcm, 0, pcm.size)
            track.play()
            activeTrack = track
        } catch (_: Exception) {
            // Gracefully ignore audio device errors so UI never crashes.
        }
    }

    override fun onDestroy() {
        textToSpeech?.stop()
        textToSpeech?.shutdown()
        textToSpeech = null
        activeTrack?.release()
        activeTrack = null
        super.onDestroy()
    }
}
