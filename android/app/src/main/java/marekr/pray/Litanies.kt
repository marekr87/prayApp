package marekr.pray

import android.content.Context
import androidx.compose.ui.graphics.Color
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

// MARK: - The litanies

/**
 * The litanies of the app – only old approved texts in the public domain (see `source` in
 * litanies.json, shared with iOS); a language without such a text shows the English one.
 */
enum class Litany(val rawValue: String) {
    LORETO("loreto");

    /** As in the prayer log: "litany.loreto" */
    val sessionId: String get() = "$ID_PREFIX$rawValue"
    val titleKey: String get() = "text_litany_$rawValue"

    companion object {
        const val ID_PREFIX = "litany."
        val TINT = Color(0.40f, 0.55f, 0.90f)

        fun fromRaw(raw: String): Litany? = entries.firstOrNull { it.rawValue == raw }

        fun fromSessionId(id: String): Litany? =
            if (id.startsWith(ID_PREFIX)) fromRaw(id.removePrefix(ID_PREFIX)) else null
    }
}

object LitanyTexts {
    @Serializable
    data class Language(
        val source: String,
        /** "Lord, have mercy" … "Christ, graciously hear us", said by all */
        val kyrie: List<String>,
        /** Each invocation with its response */
        val calls: List<List<String>>,
        val agnus: List<List<String>>,
        /** The closing versicle and response (empty in the sung Latin form) */
        val versicle: List<String>,
        val oremus: String,
        val collect: String,
    )

    private var cache: Map<String, Map<String, Language>>? = null
    private val json = Json { ignoreUnknownKeys = true }

    fun all(context: Context): Map<String, Map<String, Language>> = cache ?: runCatching {
        context.assets.open("litanies.json").bufferedReader().use {
            json.decodeFromString<Map<String, Map<String, Language>>>(it.readText())
        }
    }.getOrDefault(emptyMap()).also { cache = it }

    /** The text in that language and the language it is really in (English without a text of its own) */
    fun texts(context: Context, litany: Litany, language: AppLanguage): Pair<Language, AppLanguage>? {
        val texts = all(context)[litany.rawValue] ?: return null
        texts[language.code]?.let { return it to language }
        return texts["en"]?.let { it to AppLanguage.ENGLISH }
    }

    /** How many invocations go on one card – a screen without scrolling */
    const val CALLS_PER_CARD = 8

    /**
     * The invocations of one card: each run with the same response, then the response after a dash,
     * as the people answer
     */
    fun cardText(calls: List<List<String>>): String {
        val lines = mutableListOf<String>()
        val run = mutableListOf<String>()
        var response: String? = null
        fun close() {
            val r = response ?: return
            if (run.isEmpty()) return
            lines += run
            lines += "– $r"
            run.clear()
        }
        for (call in calls) {
            if (call.size != 2) continue
            if (call[1] != response) {
                close()
                response = call[1]
            }
            run += call[0]
        }
        close()
        return lines.joinToString("\n")
    }
}

/**
 * A litany step by step: the Kyrie, the invocations a few at a time, the Agnus Dei, the versicle
 * and the closing prayer – in the language of the rosary
 */
fun Sessions.litany(context: Context, litany: Litany, loc: Localizer): PrayerSession {
    val wanted = loc.language(LanguageDomain.ROSARY)
    val steps = mutableListOf<PrayerStep>()
    fun add(title: String, body: String) {
        steps += PrayerStep(id = steps.size, titleKey = title, bodyKey = "", literalBody = body)
    }
    LitanyTexts.texts(context, litany, wanted)?.let { (texts, language) ->
        val name = loc.string(litany.titleKey, language)
        // Without a text in this language the litany is in English – said once, at the start
        if (language != wanted) add(loc.string(litany.titleKey), loc.string("ui_angelus_english_note"))
        if (texts.kyrie.isNotEmpty()) add(name, texts.kyrie.joinToString("\n"))
        texts.calls.chunked(LitanyTexts.CALLS_PER_CARD).forEach { add(name, LitanyTexts.cardText(it)) }
        if (texts.agnus.isNotEmpty()) {
            add(name, texts.agnus.filter { it.size == 2 }.joinToString("\n\n") { "${it[0]}\n– ${it[1]}" })
        }
        if (texts.versicle.size == 2) add(name, "${texts.versicle[0]}\n\n– ${texts.versicle[1]}")
        if (texts.collect.isNotEmpty()) add(texts.oremus.ifEmpty { name }, texts.collect)
    }
    return PrayerSession(id = litany.sessionId, domain = LanguageDomain.ROSARY, titleKey = litany.titleKey,
        tint = Litany.TINT, mysterySet = null, steps = steps)
}
