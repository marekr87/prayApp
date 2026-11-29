package marekr.pray

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.exp
import kotlin.math.min
import kotlin.math.sin
import kotlin.random.Random

// MARK: - Sound types

enum class PrayerSound {
    /** A soft click when moving to another prayer */
    CLICK,
    /** A gentle tone at the start of a decade */
    DECADE_START,
    /** A quiet church bell at the end of a decade */
    DECADE_END,
    /** A short chord after finishing the whole prayer */
    FINISH;

    companion object {
        /**
         * Which sounds to play when moving between steps.
         * Tones only when moving one step forward; going back and jumping from the list just click.
         */
        fun forTransition(old: PrayerStep, new: PrayerStep): List<PrayerSound> {
            if (new.id != old.id + 1) return listOf(CLICK)
            val sounds = mutableListOf<PrayerSound>()
            if (old.decade != null && new.decade != old.decade) sounds += DECADE_END
            if (new.decade != null && old.decade != new.decade) sounds += DECADE_START
            return sounds.ifEmpty { listOf(CLICK) }
        }
    }
}

// MARK: - Playback

/**
 * Prayer sounds, all generated in code (no audio files) – the same sounds as on iOS.
 * They play as interface sounds, so they mix with music and follow the system volume.
 */
object SoundPlayer {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
    private val samples = mutableMapOf<PrayerSound, ShortArray>()
    /** Clicks have their own track, so a click never cuts off a tone that is still sounding */
    private var clickTrack: AudioTrack? = null
    private var toneTrack: AudioTrack? = null

    /** Computes the tones in the background, so the first bell does not have to be built at the end of a decade */
    fun prepare() {
        scope.launch { PrayerSound.entries.forEach { samples(it) } }
    }

    fun play(sounds: List<PrayerSound>) {
        if (sounds.isEmpty()) return
        scope.launch {
            if (PrayerSound.CLICK in sounds) clickTrack = replace(clickTrack, samples(PrayerSound.CLICK))
            val tones = sounds.filter { it != PrayerSound.CLICK }
            // Several tones (end of a decade and start of the next) play one after another
            if (tones.isNotEmpty()) toneTrack = replace(toneTrack, tones.map { samples(it) }.reduce { a, b -> a + b })
        }
    }

    fun play(sound: PrayerSound) = play(listOf(sound))

    @Synchronized
    private fun samples(sound: PrayerSound): ShortArray = samples.getOrPut(sound) {
        SoundSynth.samples(sound).map { (it.coerceIn(-1f, 1f) * Short.MAX_VALUE).toInt().toShort() }.toShortArray()
    }

    /** A new sound interrupts the previous one, so sounds do not pile up when moving quickly */
    private fun replace(old: AudioTrack?, data: ShortArray): AudioTrack? {
        old?.runCatching { stop(); release() }
        return runCatching {
            AudioTrack.Builder()
                .setAudioAttributes(AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build())
                .setAudioFormat(AudioFormat.Builder()
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .setSampleRate(SoundSynth.SAMPLE_RATE)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                    .build())
                .setTransferMode(AudioTrack.MODE_STATIC)
                .setBufferSizeInBytes(data.size * 2)
                .build()
                .apply {
                    write(data, 0, data.size)
                    play()
                }
        }.getOrNull()
    }
}

// MARK: - Sound synthesis

/** Builds the sounds sample by sample – a port of SoundSynth from the iOS app */
object SoundSynth {
    const val SAMPLE_RATE = 44_100

    fun samples(sound: PrayerSound): FloatArray = when (sound) {
        PrayerSound.CLICK -> click()
        // A single soft bell tone
        PrayerSound.DECADE_START -> bell(listOf(329.63 to 0.0))                                   // E4
        PrayerSound.DECADE_END -> churchBell()
        PrayerSound.FINISH -> bell(listOf(261.63 to 0.0, 329.63 to 0.18, 392.00 to 0.36))      // C4 E4 G4
    }

    /** A short wooden “bead” knock: two quickly fading partials and a tiny breath of noise (about 70 ms) */
    fun click(): FloatArray {
        val count = (0.07 * SAMPLE_RATE).toInt()
        return FloatArray(count) { frame ->
            val t = frame.toDouble() / SAMPLE_RATE
            val attack = min(t / 0.001, 1.0)
            val body = sin(2 * PI * 1_150 * t) * exp(-t * 75) + 0.45 * sin(2 * PI * 2_650 * t) * exp(-t * 120)
            val noise = Random.nextDouble(-1.0, 1.0) * exp(-t * 400) * 0.25
            ((body + noise) * attack * 0.32).toFloat()
        }
    }

    /** A soft, bell-like tone: the fundamental with two weaker overtones and an exponential decay */
    fun bell(notes: List<Pair<Double, Double>>): FloatArray {
        val noteLength = 1.4
        val total = (notes.maxOfOrNull { it.second } ?: 0.0) + noteLength
        val volume = 0.24
        val attack = 0.012
        return FloatArray((total * SAMPLE_RATE).toInt()) { frame ->
            val time = frame.toDouble() / SAMPLE_RATE
            var value = 0.0
            for ((frequency, delay) in notes) {
                val t = time - delay
                if (t < 0 || t >= noteLength) continue
                val envelope = min(t / attack, 1.0) * exp(-t * 2.8)
                val phase = 2 * PI * frequency * t
                value += envelope * (sin(phase) + 0.15 * sin(2 * phase) + 0.03 * sin(3 * phase))
            }
            (value * volume).toFloat()
        }
    }

    /** A church bell heard from afar: the strike note with the partials of a real bell, each fading at its own pace */
    fun churchBell(): FloatArray {
        val strike = 293.66                     // D4
        val length = 3.0
        // (ratio to the strike note, loudness, decay per second)
        val partials = listOf(
            Triple(0.5, 0.55, 0.9),     // hum
            Triple(1.0, 1.0, 1.4),      // prime
            Triple(1.183, 0.45, 1.9),   // minor-third tierce
            Triple(1.506, 0.30, 2.4),   // quint
            Triple(2.0, 0.40, 2.8),     // nominal
            Triple(2.514, 0.18, 3.6),
            Triple(3.011, 0.10, 4.5),
        )
        val count = (length * SAMPLE_RATE).toInt()
        val out = DoubleArray(count) { frame ->
            val t = frame.toDouble() / SAMPLE_RATE
            val attack = min(t / 0.004, 1.0)
            // Two slightly different frequencies beat slowly, like the hum of a large bell
            val beat = 1 + 0.25 * sin(2 * PI * 1.3 * t)
            var value = partials.sumOf { (ratio, level, decay) -> level * exp(-t * decay) * sin(2 * PI * strike * ratio * t) * beat }
            // The clapper strike: a short, soft knock at the very beginning
            value += Random.nextDouble(-1.0, 1.0) * exp(-t * 180) * 0.15
            // A gentle fade at the very end so the sound never stops abruptly
            value * attack * min((length - t) / 0.4, 1.0)
        }
        // As loud as the click
        val gain = 0.38 / maxOf(out.maxOf { abs(it) }, 0.0001)
        return FloatArray(count) { (out[it] * gain).toFloat() }
    }
}
