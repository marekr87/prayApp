package marekr.pray

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import java.util.Locale

/**
 * Reads the prayers aloud with a voice of the system (text-to-speech, usually without the internet).
 * After a step is read, the prayer moves on by itself, so one can pray without looking – as on iOS.
 */
object PrayerReader {
    private var tts: TextToSpeech? = null
    private var ready = false
    /** Waiting for the engine to start */
    private var pending: (() -> Unit)? = null
    /** Called when a text has been read to the end (not when reading was stopped) */
    private var onFinish: (() -> Unit)? = null
    private var utterance = 0
    private val main = Handler(Looper.getMainLooper())
    private var focus: AudioFocusRequest? = null

    private val attributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()

    /** Starts the engine once; `then` runs when it is ready (or at once when it already is) */
    private fun withEngine(context: Context, then: () -> Unit) {
        if (ready) return then()
        pending = then
        if (tts != null) return
        tts = TextToSpeech(context.applicationContext) { status ->
            main.post {
                ready = status == TextToSpeech.SUCCESS
                if (ready) {
                    tts?.setAudioAttributes(attributes)
                    tts?.setOnUtteranceProgressListener(listener)
                }
                pending?.takeIf { ready }?.invoke()
                pending = null
            }
        }
    }

    private val listener = object : UtteranceProgressListener() {
        override fun onStart(utteranceId: String?) {}
        override fun onError(utteranceId: String?) {}
        override fun onDone(utteranceId: String?) {
            // A short pause after each prayer, as on iOS
            main.postDelayed({
                if (utteranceId != "$utterance") return@postDelayed
                val next = onFinish
                onFinish = null
                next?.invoke()
            }, 600)
        }
    }

    private fun locale(language: AppLanguage): Locale = Locale.forLanguageTag(language.code)

    /** Whether the phone has a voice for the language (checked once the engine runs) */
    fun hasVoice(context: Context, language: AppLanguage, result: (Boolean) -> Unit) = withEngine(context) {
        result((tts?.isLanguageAvailable(locale(language)) ?: TextToSpeech.LANG_NOT_SUPPORTED) >= TextToSpeech.LANG_AVAILABLE)
    }

    /** Reads a text; `then` runs after the last word */
    fun read(context: Context, text: String, language: AppLanguage, then: () -> Unit) = withEngine(context) {
        val engine = tts ?: return@withEngine
        onFinish = null
        engine.setLanguage(locale(language))
        // A calm pace, a little slower than speech – faster or slower as set in the accessibility settings
        val chosen = context.getSharedPreferences("pray", Context.MODE_PRIVATE).getFloat(AccessibilityKeys.SPEECH_RATE, 1f)
        engine.setSpeechRate(0.92f * chosen.coerceIn(AccessibilityKeys.SPEECH_RATE_RANGE))
        requestFocus(context)
        utterance++
        onFinish = then
        engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, "$utterance")
    }

    fun stop(context: Context) {
        onFinish = null
        utterance++
        tts?.stop()
        focus?.let { context.getSystemService(AudioManager::class.java).abandonAudioFocusRequest(it) }
        focus = null
    }

    /** Other audio gets quieter while the prayer is read */
    private fun requestFocus(context: Context) {
        if (focus != null) return
        val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
            .setAudioAttributes(attributes)
            .build()
        context.getSystemService(AudioManager::class.java).requestAudioFocus(request)
        focus = request
    }
}
