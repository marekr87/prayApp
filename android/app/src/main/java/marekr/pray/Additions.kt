package marekr.pray

import android.content.Context
import android.content.SharedPreferences
import androidx.compose.ui.graphics.Color
import androidx.core.content.edit
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import java.time.LocalDate

// MARK: - Rosary with additions (dopowiedzenia)

/**
 * The rosary with additions: after the name of Jesus in every Hail Mary a short phrase about the mystery
 * is added. The ready additions come from additions_<code>.json (shared with iOS); in the own mode
 * the person writes their own addition for every Hail Mary.
 */
class RosaryAdditions(context: Context, private val prefs: SharedPreferences) {

    enum class Mode {
        /** The ready additions */
        READY,
        /** The person's own additions, typed during the prayer */
        OWN;

        val rawValue: String get() = name.lowercase()
        val titleKey: String get() = "ui_additions_$rawValue"
    }

    /** How much of the Hail Mary is prayed in a decade */
    enum class Form {
        /** Every Hail Mary whole, with the addition woven in */
        FULL,
        /** Beads 1–9 only up to the addition, “Holy Mary” on the 10th bead (for large groups) */
        SHORT;

        val rawValue: String get() = name.lowercase()
        val titleKey: String get() = "ui_additions_form_$rawValue"
    }

    /** By language code and mystery ("joyfull_1"): the sets, each with 10 phrases */
    private val table: Map<String, Map<String, List<List<String>>>> = AppLanguage.entries.associate { language ->
        language.code to runCatching {
            context.assets.open("additions_${language.code}.json").bufferedReader().use {
                json.decodeFromString<Map<String, List<List<String>>>>(it.readText())
            }
        }.getOrDefault(emptyMap())
    }

    /** By mystery: the sets that can be drawn (with a different addition on every bead) */
    private val drawable: Map<String, List<Int>> = table["en"].orEmpty().mapValues { (_, sets) ->
        val varied = sets.indices.filter { sets[it].toSet().size > 1 }
        varied.ifEmpty { sets.indices.toList() }
    }

    var mode: Mode
        get() = Mode.entries.firstOrNull { it.rawValue == prefs.getString(MODE_KEY, null) } ?: Mode.READY
        set(value) = prefs.edit { putString(MODE_KEY, value.rawValue) }

    var form: Form
        get() = Form.entries.firstOrNull { it.rawValue == prefs.getString(FORM_KEY, null) } ?: Form.FULL
        set(value) = prefs.edit { putString(FORM_KEY, value.rawValue) }

    /** The ready addition in a language (falls back to English); `variant` picks the set */
    fun ready(key: String, language: AppLanguage, variant: Int = 0): String? {
        val (group, bead) = parse(key) ?: return null
        for (code in listOf(language.code, "en")) {
            val set = table[code]?.get(group)?.getOrNull(variant) ?: continue
            if (bead <= set.size) return set[bead - 1]
        }
        return null
    }

    /**
     * The set drawn for a mystery. The draw depends on when the prayer was started, so it stays the same
     * for the whole rosary and changes with the next one – the same draw as on iOS.
     */
    fun variant(key: String, seed: Long): Int {
        val group = parse(key)?.first ?: return 0
        val choices = drawable[group] ?: return 0
        if (choices.size <= 1) return choices.firstOrNull() ?: 0
        return choices[draw(group, seed, choices.size)]
    }

    // MARK: Own additions

    @Serializable
    private data class OwnRun(val run: String, val day: Long, val texts: Map<String, String>)

    /** Own additions of this praying, by key – empty for another praying or another day */
    fun ownAdditions(sessionId: String, seed: Long): Map<String, String> {
        val stored = prefs.getString(ownStorageKey(sessionId), null)
            ?.let { runCatching { json.decodeFromString<OwnRun>(it) }.getOrNull() } ?: return emptyMap()
        if (stored.run != seed.toString() || stored.day != LocalDate.now().toEpochDay()) return emptyMap()
        return stored.texts
    }

    fun own(key: String, sessionId: String, seed: Long): String = ownAdditions(sessionId, seed)[key].orEmpty()

    fun setOwn(text: String, key: String, sessionId: String, seed: Long) {
        val texts = ownAdditions(sessionId, seed).toMutableMap()
        val value = text.trim().ifEmpty { null }
        // Nothing to write – also keeps an earlier praying from being replaced by an empty one
        if (texts[key] == value) return
        if (value == null) texts.remove(key) else texts[key] = value
        val run = OwnRun(seed.toString(), LocalDate.now().toEpochDay(), texts)
        prefs.edit { putString(ownStorageKey(sessionId), json.encodeToString(run)) }
    }

    /** Own additions belong to one praying only – the next one starts with empty fields */
    fun clearOwn(sessionId: String) = prefs.edit { remove(ownStorageKey(sessionId)) }

    private fun ownStorageKey(sessionId: String) = "$OWN_KEY.$sessionId"

    companion object {
        const val MODE_KEY = "additions.mode"
        const val FORM_KEY = "additions.form"
        const val OWN_KEY = "additions.own"
        val TINT = Color(0.30f, 0.66f, 0.78f)

        private val json = Json { ignoreUnknownKeys = true }

        /** Whether “Holy Mary…” is prayed on this bead. The short form keeps it for the 10th bead. */
        fun includesRest(decade: Int?, bead: Int, form: Form): Boolean =
            form == Form.FULL || decade == null || bead == 10

        /** The three Hail Marys at the beginning – always the same: for faith, hope and love */
        fun introKey(bead: Int) = "intro.$bead"
        fun isIntro(key: String) = key.startsWith("intro.")

        /** A Hail Mary of a decade, e.g. "joyfull_1.3" */
        fun key(set: MysterySet, decade: Int, bead: Int) = "${set.rawValue}_$decade.$bead"

        /** SplitMix64 on unsigned 64-bit values with wrapping, like `&+` and `&*` in Swift – the same draw as iOS */
        internal fun draw(group: String, seed: Long, count: Int): Int {
            var hash = 0L
            group.codePoints().forEach { hash = hash * 31 + it }
            var z = seed.toULong() + hash.toULong() * 0x9E3779B97F4A7C15uL
            z = (z xor (z shr 30)) * 0xBF58476D1CE4E5B9uL
            z = (z xor (z shr 27)) * 0x94D049BB133111EBuL
            z = z xor (z shr 31)
            return (z % count.toULong()).toInt()
        }

        /** "joyfull_1.3" → ("joyfull_1", 3) */
        private fun parse(key: String): Pair<String, Int>? {
            val parts = key.split(".")
            val bead = parts.getOrNull(1)?.toIntOrNull()
            if (parts.size != 2 || bead == null || bead < 1) return null
            return parts[0] to bead
        }

        /** Where the name of Jesus ends in the Hail Mary of each language (and how it is written there) */
        private val anchors = mapOf(
            AppLanguage.POLISH to ("Jezus" to "Jezus"),
            AppLanguage.ENGLISH to ("Jesus" to "Jesus"),
            AppLanguage.LATIN to ("Iesus" to "Iesus"),
            AppLanguage.GERMAN to ("Leibes Jesu" to "Leibes, Jesus"),
            AppLanguage.FRENCH to ("est béni" to "est béni"),
            AppLanguage.ITALIAN to ("Gesù" to "Gesù"),
            AppLanguage.SPANISH to ("Jesús" to "Jesús"),
            AppLanguage.PORTUGUESE to ("Jesus" to "Jesus"),
            AppLanguage.DUTCH to ("Jezus" to "Jezus"),
            AppLanguage.SWEDISH to ("Jesus" to "Jesus"),
            AppLanguage.CROATIAN to ("Isus" to "Isus"),
            AppLanguage.TURKISH to ("İsa" to "İsa"),
        )

        /** The Hail Mary split after the name of Jesus: “…the fruit of thy womb, Jesus” and “Holy Mary…” */
        fun split(hailMary: String, language: AppLanguage): Pair<String, String>? {
            val (find, replace) = anchors[language] ?: return null
            val start = hailMary.indexOf(find).takeIf { it >= 0 } ?: return null
            val first = hailMary.substring(0, start) + replace
            val rest = hailMary.substring(start + find.length).dropWhile { it in ".,:;" || it.isWhitespace() }
            return first to rest
        }

        /** The Hail Mary with the addition; without the rest (short form) it ends with the addition */
        fun compose(hailMary: String, addition: String, language: AppLanguage, includesRest: Boolean = true): String {
            val trimmed = addition.trim()
            val (first, rest) = split(hailMary, language) ?: return hailMary
            if (trimmed.isEmpty()) return if (includesRest) hailMary else "$first…"
            return if (includesRest) "$first, $trimmed. $rest" else "$first, $trimmed."
        }
    }
}

// MARK: - Building the prayer

/** The rosary with an addition in every Hail Mary (the same steps as the rosary) */
fun Sessions.rosaryWithAdditions(set: MysterySet, mode: RosaryAdditions.Mode, form: RosaryAdditions.Form): PrayerSession {
    val plain = rosary(set)
    val steps = plain.steps.map { step ->
        // Every Hail Mary is a bead – its number picks the addition (the three at the beginning: faith, hope and love)
        if (step.titleKey != "hail_mary" || step.beadFilled <= 0) return@map step
        step.copy(additionKey = step.decade?.let { RosaryAdditions.key(set, it, step.beadFilled) }
            ?: RosaryAdditions.introKey(step.beadFilled))
    }
    return plain.copy(
        id = "${SessionInfo.ADDITIONS_PREFIX}${set.rawValue}",
        titleKey = "text_rosary_additions",
        steps = steps,
        additionsMode = mode,
        additionsForm = form,
    )
}

// MARK: - Texts of the steps

/** The addition shown in a step (null when there is none or an own one was not written yet) */
fun RosaryAdditions.addition(step: PrayerStep, session: PrayerSession, loc: Localizer, seed: Long): String? {
    val key = step.additionKey ?: return null
    val mode = session.additionsMode ?: return null
    // The three Hail Marys at the beginning have fixed additions in both modes
    if (RosaryAdditions.isIntro(key) || mode == RosaryAdditions.Mode.READY) {
        return ready(key, loc.language(session.domain), variant(key, seed))
    }
    return own(key, session.id, seed).ifEmpty { null }
}

/** The hint in the own mode – the ready addition of the same draw */
fun RosaryAdditions.hint(key: String, session: PrayerSession, loc: Localizer, seed: Long): String? =
    ready(key, loc.language(session.domain), variant(key, seed))

/** The Hail Mary of the step split around the addition */
fun Localizer.hailMaryParts(step: PrayerStep, session: PrayerSession): Pair<String, String>? {
    if (step.additionKey == null) return null
    return RosaryAdditions.split(string(step.bodyKey, session.domain), language(session.domain))
}

/** Whether the step ends with “Holy Mary…” (always, except beads 1–9 of a decade in the short form) */
fun includesRest(step: PrayerStep, session: PrayerSession): Boolean =
    RosaryAdditions.includesRest(step.decade, step.beadFilled, session.additionsForm ?: RosaryAdditions.Form.FULL)
