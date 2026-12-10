package marekr.pray

import android.content.Context
import androidx.compose.ui.graphics.Color
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

// MARK: - The Way of the Cross

/**
 * The Stations of the Cross from old prayer books in the public domain (see `source` in
 * viacrucis.json, shared with iOS). Languages without such a text show the English one.
 */
object WayOfTheCross {
    const val SESSION_ID = "viacrucis"
    const val TITLE_KEY = "text_way_of_cross"
    val TINT = Color(0.55f, 0.32f, 0.62f)

    @Serializable
    data class Station(
        /** "Stacja I" */
        val station: String,
        val title: String,
        /** The readings with their references, the meditation and the prayer */
        val text: String,
    )

    @Serializable
    data class Closing(val title: String, val text: String)

    @Serializable
    data class Language(
        val source: String,
        /** The prayer before the first station */
        val opening: Closing? = null,
        val stations: List<Station>,
        val closing: Closing? = null,
    )

    private var cache: Map<String, Language>? = null
    private val json = Json { ignoreUnknownKeys = true }

    fun all(context: Context): Map<String, Language> = cache ?: runCatching {
        context.assets.open("viacrucis.json").bufferedReader().use { json.decodeFromString<Map<String, Language>>(it.readText()) }
    }.getOrDefault(emptyMap()).also { cache = it }

    fun texts(context: Context, language: AppLanguage): Pair<Language, AppLanguage>? {
        val all = all(context)
        all[language.code]?.let { return it to language }
        return all["en"]?.let { it to AppLanguage.ENGLISH }
    }
}

/** One card for each station, then the closing prayer – in the language of the rosary */
fun Sessions.wayOfTheCross(context: Context, loc: Localizer): PrayerSession {
    val wanted = loc.language(LanguageDomain.ROSARY)
    val steps = mutableListOf<PrayerStep>()
    fun add(title: String, body: String) {
        // Shown like the announcement of a mystery: a large title and the text in the reading size
        steps += PrayerStep(id = steps.size, titleKey = title, bodyKey = "", isAnnouncement = true, literalBody = body)
    }
    WayOfTheCross.texts(context, wanted)?.let { (texts, language) ->
        if (language != wanted) add(loc.string(WayOfTheCross.TITLE_KEY), loc.string("ui_angelus_english_note"))
        texts.opening?.let { add(it.title, it.text) }
        texts.stations.forEach { add("${it.station}\n${it.title}", it.text) }
        texts.closing?.let { add(it.title, it.text) }
    }
    return PrayerSession(id = WayOfTheCross.SESSION_ID, domain = LanguageDomain.ROSARY, titleKey = WayOfTheCross.TITLE_KEY,
        tint = WayOfTheCross.TINT, mysterySet = null, steps = steps)
}
