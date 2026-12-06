package marekr.pray

import android.content.Context
import androidx.compose.ui.graphics.Color
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import java.time.LocalDate

/**
 * The Angelus and the Regina Caeli with their official texts (angelus.json, shared with iOS, with the
 * source of each language). Languages without an official text (Turkish) use English with a short note.
 */
object AngelusTexts {
    @Serializable
    data class Angelus(val versicles: List<List<String>>, val oremus: String, val collect: String)

    @Serializable
    data class Regina(val antiphon: String, val versicle: String, val response: String, val oremus: String, val collect: String)

    @Serializable
    data class Language(val source: String, val angelus: Angelus, val regina: Regina)

    private var cache: Map<String, Language>? = null
    private val json = Json { ignoreUnknownKeys = true }

    fun all(context: Context): Map<String, Language> = cache ?: runCatching {
        context.assets.open("angelus.json").bufferedReader().use { json.decodeFromString<Map<String, Language>>(it.readText()) }
    }.getOrDefault(emptyMap()).also { cache = it }

    /** The texts for a language and the language they are really in (English when there is no official text) */
    fun texts(context: Context, language: AppLanguage): Pair<Language, AppLanguage>? {
        val all = all(context)
        all[language.code]?.let { return it to language }
        return all["en"]?.let { it to AppLanguage.ENGLISH }
    }
}

val ANGELUS_TINT = Color(0.93f, 0.70f, 0.32f)

/** The Angelus – or, from Easter to Pentecost, the Regina Caeli – in the language of the rosary */
fun Sessions.angelus(context: Context, loc: Localizer, date: LocalDate = LocalDate.now()): PrayerSession {
    val regina = Liturgy.isEasterSeason(date)
    val wanted = loc.language(LanguageDomain.ROSARY)
    val titleKey = if (regina) "text_regina_caeli" else "ui_angelus_reminder"
    val steps = mutableListOf<PrayerStep>()
    // Titles that are not keys are shown as they are
    fun add(title: String, body: String) {
        steps += PrayerStep(id = steps.size, titleKey = title, bodyKey = "", literalBody = body)
    }
    // The versicle, and below it the response after a dash – as in prayer books
    fun versicle(v: String, r: String) = "$v\n\n– $r"

    val found = AngelusTexts.texts(context, wanted)
    if (found != null) {
        val (texts, language) = found
        if (language != wanted) add(loc.string(titleKey), loc.string("ui_angelus_english_note"))
        val name = loc.string(titleKey, language)
        if (regina) {
            val r = texts.regina
            add(name, r.antiphon)
            if (r.versicle.isNotEmpty()) add(name, versicle(r.versicle, r.response))
            if (r.collect.isNotEmpty()) add(r.oremus, r.collect)
        } else {
            val a = texts.angelus
            a.versicles.forEachIndexed { index, pair ->
                if (pair.size != 2) return@forEachIndexed
                add(name, versicle(pair[0], pair[1]))
                // A Hail Mary after each of the first three versicles
                if (index < 3) add(loc.string("hail_mary", language), loc.string("hail_mary_prayer", language))
            }
            add(a.oremus, a.collect)
            add(loc.string("glory_be", language), loc.string("glory_be_prayer", language))
        }
    }
    return PrayerSession(id = if (regina) "regina" else "angelus", domain = LanguageDomain.ROSARY, titleKey = titleKey,
        tint = ANGELUS_TINT, mysterySet = null, steps = steps)
}
