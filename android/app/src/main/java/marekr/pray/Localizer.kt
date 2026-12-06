package marekr.pray

import android.content.Context
import android.content.SharedPreferences
import android.os.LocaleList
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.content.edit
import kotlinx.serialization.json.Json
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle
import java.util.Locale

// MARK: - Languages

enum class AppLanguage(val code: String, val nativeName: String) {
    POLISH("pl", "Polski"),
    ENGLISH("en", "English"),
    LATIN("la", "Latina"),
    GERMAN("de", "Deutsch"),
    FRENCH("fr", "Français"),
    ITALIAN("it", "Italiano"),
    SPANISH("es", "Español"),
    PORTUGUESE("pt", "Português"),
    DUTCH("nl", "Nederlands"),
    SWEDISH("sv", "Svenska"),
    CROATIAN("hr", "Hrvatski"),
    TURKISH("tr", "Türkçe");

    /** The key in prayers.json and in the saved settings, e.g. "polish" – the same as on iOS */
    val rawValue: String get() = name.lowercase()

    companion object {
        fun fromRaw(raw: String?): AppLanguage? = entries.firstOrNull { it.rawValue == raw }

        /** The first supported language from the phone settings (English when none is supported) */
        fun fromSystem(tags: List<String> = systemLanguageTags()): AppLanguage {
            for (tag in tags) {
                val code = Locale.forLanguageTag(tag).language
                entries.firstOrNull { it.code == code }?.let { return it }
            }
            return ENGLISH
        }

        /** Order of the language lists: the system language first (under "System"), then the rest */
        fun ordered(system: AppLanguage = fromSystem()): List<AppLanguage> = listOf(system) + entries.filter { it != system }

        private fun systemLanguageTags(): List<String> {
            val list = LocaleList.getDefault()
            return (0 until list.size()).map { list[it].toLanguageTag() }
        }
    }
}

// MARK: - Areas with their own language

enum class LanguageDomain(val titleKey: String) {
    APP("ui_app"),
    ROSARY("text_rosary"),
    POMPEIAN("text_pompeian"),
    CHAPLET("text_chaplet");

    val storageKey: String get() = "language.${name.lowercase()}"
}

// MARK: - Translations

/**
 * The texts of the app and the prayers: prayers.json (shared with iOS) and extras.json
 * (exported from L10n.swift). The chosen languages are Compose state, so screens redraw on change.
 */
class Localizer(context: Context, private val prefs: SharedPreferences) {

    private val table: Map<String, Map<String, String>> = readTable(context, "prayers.json")
    /** Texts written for Android (e.g. “Android settings” instead of “iOS Settings”) come first */
    private val extras: Map<String, Map<String, String>> =
        readTable(context, "extras.json") + readTable(context, "extras_android.json")

    /**
     * The phone's language (English if the app does not have it), like the system theme.
     * Compose state, so the lists redraw when it changes while the app is open.
     */
    var defaultLanguage by mutableStateOf(AppLanguage.fromSystem())
        private set

    /** Last selected languages. A domain without a stored choice follows the system language. */
    private val languages = mutableStateMapOf<LanguageDomain, AppLanguage>().apply {
        for (domain in LanguageDomain.entries) {
            put(domain, AppLanguage.fromRaw(prefs.getString(domain.storageKey, null)) ?: defaultLanguage)
        }
    }

    /** App language (interface, notifications, history) */
    val language: AppLanguage get() = language(LanguageDomain.APP)

    fun language(domain: LanguageDomain): AppLanguage = languages[domain] ?: defaultLanguage

    /** Choosing the system language removes the stored choice, so the domain follows the system again */
    fun select(language: AppLanguage, domain: LanguageDomain = LanguageDomain.APP) {
        languages[domain] = language
        prefs.edit {
            if (language == defaultLanguage) remove(domain.storageKey) else putString(domain.storageKey, language.rawValue)
        }
    }

    /**
     * Reads the system language again (Android does not always restart the app after it changes)
     * and moves the domains without a stored choice to it. Returns whether the app language changed.
     */
    fun refreshSystemLanguage(): Boolean {
        val appBefore = language
        defaultLanguage = AppLanguage.fromSystem()
        for (domain in LanguageDomain.entries) {
            if (!prefs.contains(domain.storageKey)) languages[domain] = defaultLanguage
        }
        return language != appBefore
    }

    /** One choice for the whole app and all prayers (the globe on the home screen) */
    fun selectAll(language: AppLanguage) {
        LanguageDomain.entries.forEach { select(language, it) }
    }

    /** Defaults: everything follows the system language */
    fun resetLanguages() = selectAll(defaultLanguage)

    /** Whether all areas use the same language */
    val usesSingleLanguage: Boolean get() = LanguageDomain.entries.map { language(it) }.toSet().size == 1

    /** A text in a given language (e.g. English when a prayer has no official text in the chosen one) */
    fun string(key: String, lang: AppLanguage): String {
        table[lang.rawValue]?.get(key)?.takeIf { it.isNotEmpty() }?.let { return it }
        extraValue(key, lang.code)?.let { return it }
        table[AppLanguage.ENGLISH.rawValue]?.get(key)?.takeIf { it.isNotEmpty() }?.let { return it }
        return key
    }

    /** Order: language file → extra texts in that language → extra texts in English → English file */
    fun string(key: String, domain: LanguageDomain = LanguageDomain.APP): String {
        val lang = language(domain)
        table[lang.rawValue]?.get(key)?.takeIf { it.isNotEmpty() }?.let { return it }
        extraValue(key, lang.code)?.let { return it }
        table[AppLanguage.ENGLISH.rawValue]?.get(key)?.takeIf { it.isNotEmpty() }?.let { return it }
        return key
    }

    /** Text with a capitalized first letter; prayer names have every word capitalized */
    fun title(key: String, domain: LanguageDomain = LanguageDomain.APP): String {
        val text = string(key, domain)
        if (key !in PRAYER_NAME_KEYS) return text.capitalizedFirst()
        return titleCased(text, language(domain))
    }

    /** Comma-separated values, e.g. days of the week */
    fun list(key: String, domain: LanguageDomain = LanguageDomain.APP): List<String> =
        string(key, domain).split(",").map { it.trim() }

    /** Whether the extra text exists in the given language (without falling back to English) */
    fun hasExtra(key: String, code: String): Boolean = extras[key]?.get(code).isNullOrEmpty().not()

    private fun extraValue(key: String, code: String): String? {
        val entry = extras[key] ?: return null
        return entry[code] ?: entry["en"]
    }

    /** Prayer name from the log, e.g. "Rosary · Joyful Mysteries" (in the app language) */
    fun sessionTitle(id: String): String {
        val base = title(SessionInfo.titleKey(id))
        val set = SessionInfo.mysterySet(id) ?: return base
        return "$base · ${string(set.titleKey)}"
    }

    /** Date in the app language (Latin – numeric format) */
    fun format(date: LocalDate, style: FormatStyle = FormatStyle.MEDIUM): String {
        if (language == AppLanguage.LATIN) return date.format(DateTimeFormatter.ofPattern("dd.MM.yyyy"))
        return date.format(DateTimeFormatter.ofLocalizedDate(style).withLocale(Locale.forLanguageTag(language.code)))
    }

    /** Section title used in the step list */
    fun sectionTitle(kind: StepSection.Kind, session: PrayerSession): String = when (kind) {
        StepSection.Kind.Intro -> string("ui_intro")
        StepSection.Kind.Ending -> string("ui_ending")
        is StepSection.Kind.Decade -> session.mysterySet
            ?.let { "${kind.number}. ${string(it.mysteryKey(kind.number), session.domain)}" }
            ?: string("ui_decade").replace("%d", kind.number.toString())
    }

    /** The full text of a step – the prayer or the rose intention */
    fun stepBody(step: PrayerStep, session: PrayerSession): String =
        step.literalBody ?: string(step.bodyKey, session.domain)

    companion object {
        private val PRAYER_NAME_KEYS = setOf("text_rosary", "text_chaplet", "text_pompeian", "text_rose")

        /** Short connecting words that stay lowercase inside a name */
        private val MINOR_WORDS = mapOf(
            AppLanguage.POLISH to setOf("do"),
            AppLanguage.ENGLISH to setOf("of", "the"),
            AppLanguage.FRENCH to setOf("de", "la", "du", "des"),
            AppLanguage.ITALIAN to setOf("della", "di", "del"),
            AppLanguage.SPANISH to setOf("de", "la", "del"),
            AppLanguage.PORTUGUESE to setOf("da", "de", "do"),
            AppLanguage.DUTCH to setOf("van", "de", "het"),
        )

        fun titleCased(text: String, language: AppLanguage): String {
            // Uppercase according to the language rules (e.g. Turkish i → İ)
            val locale = Locale.forLanguageTag(language.code)
            val minor = MINOR_WORDS[language].orEmpty()
            return text.split(" ").mapIndexed { index, word ->
                when {
                    index > 0 && word.lowercase(locale) in minor -> word.lowercase(locale)
                    word.isEmpty() -> word
                    else -> word.substring(0, 1).uppercase(locale) + word.substring(1)
                }
            }.joinToString(" ")
        }

        private val json = Json { ignoreUnknownKeys = true }

        private fun readTable(context: Context, name: String): Map<String, Map<String, String>> =
            runCatching {
                context.assets.open(name).bufferedReader().use { json.decodeFromString<Map<String, Map<String, String>>>(it.readText()) }
            }.getOrDefault(emptyMap())
    }
}

fun String.capitalizedFirst(): String = replaceFirstChar { it.uppercase() }
