package com.coiny.coiny

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.os.Build
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.speech.tts.TextToSpeech
import android.speech.tts.Voice
import android.util.Base64
import androidx.credentials.CredentialManager
import androidx.credentials.CustomCredential
import androidx.credentials.GetCredentialRequest
import androidx.credentials.exceptions.GetCredentialCancellationException
import androidx.credentials.exceptions.GetCredentialException
import androidx.credentials.exceptions.NoCredentialException
import com.google.android.libraries.identity.googleid.GetGoogleIdOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
import com.google.android.libraries.identity.googleid.GoogleIdTokenParsingException
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import java.security.KeyStore
import java.util.Locale
import java.util.UUID
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec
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
    private val authScope = CoroutineScope(SupervisorJob() + Dispatchers.Main)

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

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "coiny/secure_storage"
        ).setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "read" -> {
                        val key = call.argument<String>("key")
                        if (key.isNullOrBlank()) {
                            result.success(null)
                        } else {
                            result.success(readSecureValue(key))
                        }
                    }
                    "write" -> {
                        val key = call.argument<String>("key")
                        val value = call.argument<String>("value")
                        if (key.isNullOrBlank() || value == null) {
                            result.success(false)
                        } else {
                            writeSecureValue(key, value)
                            result.success(true)
                        }
                    }
                    "delete" -> {
                        val key = call.argument<String>("key")
                        if (!key.isNullOrBlank()) {
                            deleteSecureValue(key)
                        }
                        result.success(true)
                    }
                    "deleteAll" -> {
                        clearSecureValues()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("secure_storage_error", e.message, null)
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "coiny/google_auth"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "signIn" -> {
                    val serverClientId = call.argument<String>("serverClientId")?.trim()
                    if (serverClientId.isNullOrEmpty()) {
                        result.error(
                            "google_not_configured",
                            "Web OAuth Client ID (serverClientId) is required for Android Google Sign-In.",
                            null
                        )
                        return@setMethodCallHandler
                    }
                    signInWithGoogleCredentialManager(serverClientId, result)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun signInWithGoogleCredentialManager(
        serverClientId: String,
        result: MethodChannel.Result
    ) {
        val credentialManager = CredentialManager.create(this)
        val googleIdOption = GetGoogleIdOption.Builder()
            .setFilterByAuthorizedAccounts(false)
            .setServerClientId(serverClientId)
            .setAutoSelectEnabled(false)
            .build()
        val request = GetCredentialRequest.Builder()
            .addCredentialOption(googleIdOption)
            .build()

        authScope.launch {
            try {
                val response = credentialManager.getCredential(
                    request = request,
                    context = this@MainActivity
                )
                val credential = response.credential
                if (credential is CustomCredential &&
                    credential.type == GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL
                ) {
                    val googleCredential = GoogleIdTokenCredential.createFrom(credential.data)
                    result.success(googleCredential.idToken)
                } else {
                    result.error(
                        "unexpected_credential",
                        "Unexpected credential type returned by Android Credential Manager.",
                        null
                    )
                }
            } catch (_: GetCredentialCancellationException) {
                result.success(null)
            } catch (e: NoCredentialException) {
                result.error(
                    "no_google_account",
                    "No Google account is available on this device. Add a Google account in Android Settings or sign in with Email/Password or OTP.",
                    e.message
                )
            } catch (e: GoogleIdTokenParsingException) {
                result.error(
                    "token_parse_error",
                    "Could not parse the Google ID token returned by the device.",
                    e.message
                )
            } catch (e: GetCredentialException) {
                result.error(
                    "google_credential_error",
                    e.errorMessage?.toString()
                        ?: "Google Sign-In failed. Check your network connection and Google Cloud SHA-1 configuration.",
                    e.type
                )
            } catch (e: Exception) {
                result.error(
                    "google_signin_error",
                    e.message ?: "Unexpected error during Android Google Sign-In.",
                    null
                )
            }
        }
    }

    private fun getOrCreateKeystoreKey(): SecretKey {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
            throw UnsupportedOperationException(
                "Android Keystore AES-GCM requires Android 6.0 (API 23) or higher."
            )
        }
        val alias = "coiny_auth_aes_key_v1"
        val keyStore = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val existing = keyStore.getKey(alias, null) as? SecretKey
        if (existing != null) {
            return existing
        }
        val keyGenerator = KeyGenerator.getInstance(
            KeyProperties.KEY_ALGORITHM_AES,
            "AndroidKeyStore"
        )
        val spec = KeyGenParameterSpec.Builder(
            alias,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
        )
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .build()
        keyGenerator.init(spec)
        return keyGenerator.generateKey()
    }

    private fun writeSecureValue(key: String, value: String) {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, getOrCreateKeystoreKey())
        val iv = cipher.iv
        val ciphertext = cipher.doFinal(value.toByteArray(Charsets.UTF_8))
        val payload = ByteArray(1 + iv.size + ciphertext.size)
        payload[0] = iv.size.toByte()
        System.arraycopy(iv, 0, payload, 1, iv.size)
        System.arraycopy(ciphertext, 0, payload, 1 + iv.size, ciphertext.size)
        val encoded = Base64.encodeToString(payload, Base64.NO_WRAP)
        getSharedPreferences("coiny_secure_vault", Context.MODE_PRIVATE)
            .edit()
            .putString(key, encoded)
            .apply()
    }

    private fun readSecureValue(key: String): String? {
        val encoded = getSharedPreferences("coiny_secure_vault", Context.MODE_PRIVATE)
            .getString(key, null) ?: return null
        val payload = Base64.decode(encoded, Base64.NO_WRAP)
        if (payload.size < 2) return null
        val ivLen = payload[0].toInt() and 0xFF
        if (payload.size <= 1 + ivLen) return null
        val iv = payload.copyOfRange(1, 1 + ivLen)
        val ciphertext = payload.copyOfRange(1 + ivLen, payload.size)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, getOrCreateKeystoreKey(), GCMParameterSpec(128, iv))
        val plaintext = cipher.doFinal(ciphertext)
        return String(plaintext, Charsets.UTF_8)
    }

    private fun deleteSecureValue(key: String) {
        getSharedPreferences("coiny_secure_vault", Context.MODE_PRIVATE)
            .edit()
            .remove(key)
            .apply()
    }

    private fun clearSecureValues() {
        getSharedPreferences("coiny_secure_vault", Context.MODE_PRIVATE)
            .edit()
            .clear()
            .apply()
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
        authScope.cancel()
        textToSpeech?.stop()
        textToSpeech?.shutdown()
        textToSpeech = null
        activeTrack?.release()
        activeTrack = null
        super.onDestroy()
    }
}
