package marekr.pray

import android.content.Context
import androidx.compose.ui.graphics.Color
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

// MARK: - Categories

/** The four albums of the collection, in the order they appear behind the "Collection" tile */
enum class CardCategory(val rawValue: String, val titleKey: String, val tint: Color) {
    SAINTS("saints", "ui_saints", Color(0.85f, 0.65f, 0.25f)),
    BIBLE_PEOPLE("bible_people", "ui_bible_people", Color(0.35f, 0.55f, 0.40f)),
    BIBLE_EVENTS("bible_events", "ui_bible_events", Color(0.30f, 0.45f, 0.70f)),
    POPES("popes", "ui_popes", Color(0.60f, 0.30f, 0.35f));

    companion object {
        fun fromRaw(raw: String): CardCategory? = entries.firstOrNull { it.rawValue == raw }
    }
}

// MARK: - One card

/**
 * The stained-glass window of a card: the scene behind (sea, mountain, night…) and two emblems –
 * the main one and a second motif from the card's story (names of SF Symbols, chosen by
 * tools/cards/art.py; Android draws Material icons in their place, see CardIcons)
 */
@Serializable
data class CardPicture(val main: String, val second: String, val scene: String)

/** One entry of saints.json, bible_people.json, bible_events.json or popes.json (shared with iOS) */
@Serializable
private data class CardData(
    val id: String,
    val years: String,
    val symbol: String,
    val color: String,
    val name: List<String>,
    /** Saints: the patronage */
    val patron: List<String>? = null,
    /** Bible: the book and chapters; popes: the number in the line of popes */
    val tag: List<String>? = null,
    val bio: List<String>,
    /** Saints: the day of the memorial, "MM-DD" */
    val feast: String? = null,
    /** A card that comes with an achievement rather than at random */
    val achievement: String? = null,
    val art: CardPicture? = null,
)

/** One card of any album. Texts are in the 12 app languages, in the order of `LANGUAGE_ORDER`. */
data class Card(
    val category: CardCategory,
    /** The id within the album (e.g. "joseph", "creation", "p_leo14") */
    val cardId: String,
    val years: String,
    val color: String,
    val names: List<String>,
    val lines: List<String>,
    val bios: List<String>,
    val feast: String?,
    val achievement: String?,
    val picture: CardPicture,
) {
    /** Unique across all the albums */
    val id: String get() = "${category.rawValue}:$cardId"

    private fun text(list: List<String>, language: AppLanguage): String {
        val index = LANGUAGE_ORDER.indexOf(language).takeIf { it >= 0 } ?: 1
        return list.getOrNull(index) ?: list.getOrNull(1).orEmpty()
    }

    fun name(language: AppLanguage) = text(names, language)
    fun line(language: AppLanguage) = text(lines, language)
    fun bio(language: AppLanguage) = text(bios, language)

    val tint: Color
        get() {
            val hex = color.removePrefix("#").toLongOrNull(16) ?: 0x6B4E9B
            return Color(((hex shr 16) and 0xFF) / 255f, ((hex shr 8) and 0xFF) / 255f, (hex and 0xFF) / 255f)
        }

    val month: Int? get() = feast?.take(2)?.toIntOrNull()
    val day: Int? get() = feast?.takeLast(2)?.toIntOrNull()

    /** The memorial as a date (any year – for showing the day and month) */
    fun feastDate(year: Int = 2001): LocalDate? {
        val m = month ?: return null
        return runCatching { LocalDate.of(year, m, day ?: 1) }.getOrNull()
    }

    companion object {
        val LANGUAGE_ORDER = listOf(AppLanguage.POLISH, AppLanguage.ENGLISH, AppLanguage.LATIN, AppLanguage.GERMAN,
            AppLanguage.FRENCH, AppLanguage.ITALIAN, AppLanguage.SPANISH, AppLanguage.PORTUGUESE, AppLanguage.DUTCH,
            AppLanguage.SWEDISH, AppLanguage.CROATIAN, AppLanguage.TURKISH)
    }
}

// MARK: - The collection

object CardCollection {
    private val json = Json { ignoreUnknownKeys = true }
    private var cache: List<Card>? = null

    /** Every card, album after album (saints through the year, the rest in chronological order) */
    fun all(context: Context): List<Card> = cache ?: CardCategory.entries.flatMap { load(context, it) }.also { cache = it }

    fun byId(context: Context): Map<String, Card> = all(context).associateBy { it.id }

    fun cards(context: Context, category: CardCategory): List<Card> = all(context).filter { it.category == category }

    private fun load(context: Context, category: CardCategory): List<Card> = runCatching {
        context.assets.open("${category.rawValue}.json").bufferedReader().use { parse(category, it.readText()) }
    }.getOrDefault(emptyList())

    /** The cards of one album from its JSON file */
    fun parse(category: CardCategory, text: String): List<Card> {
        val list = json.decodeFromString<List<CardData>>(text)
        val cards = list.map { data ->
            Card(category, data.id, data.years, data.color, data.name, data.patron ?: data.tag ?: emptyList(), data.bio,
                data.feast, data.achievement, data.art ?: CardPicture("sparkles", "sparkles", "sky"))
        }
        // The album of saints goes through the year, from January (a stable sort, as on iOS)
        return if (category == CardCategory.SAINTS) cards.sortedWith(compareBy({ it.month ?: 0 }, { it.day ?: 0 })) else cards
    }

    /** After this many days of prayer every card is collected */
    const val DAYS_TO_COMPLETE = 365
    /** Extra cards that every achievement brings */
    const val BONUS_PER_ACHIEVEMENT = 3

    /** What can bring cards: a day of prayer (its number) or an achievement (its id) */
    private sealed interface UnlockEvent {
        data class PrayerDay(val number: Int) : UnlockEvent
        data class AchievementEvent(val id: String) : UnlockEvent

        /** On the same moment, the day comes before the achievement */
        val order: Int get() = if (this is PrayerDay) 0 else 1

        /** Mixed into the seed of the draw, so that a day and an achievement on it draw different cards (FNV-1a) */
        val salt: ULong
            get() = when (this) {
                is PrayerDay -> 1UL
                is AchievementEvent -> fnv1a(id)
            }
    }

    /**
     * When each card was collected, worked out from the history – the same on every device and
     * the same as on iOS:
     * - every day of prayer brings at least one card, and as many as needed so that after
     *   `DAYS_TO_COMPLETE` days of prayer the whole collection is complete;
     * - on a saint's memorial, that saint's card comes first;
     * - the other cards are drawn at random (the draw depends only on the date); a drawn saint is
     *   the one whose memorial comes next;
     * - every achievement brings `BONUS_PER_ACHIEVEMENT` cards at once, and a few cards come only with
     *   their achievement (e.g. Bartolo Longo with the Pompeian novena).
     */
    fun unlocks(
        log: List<PrayerLogEntry>,
        achievements: Map<String, AchievementStatus>,
        cards: List<Card>,
        zone: ZoneId = ZoneId.systemDefault(),
    ): Map<String, Long> {
        val total = cards.size
        if (total == 0) return emptyMap()
        val memorial: List<Int?> = cards.map { card -> card.month?.let { dayOfYear(it, card.day ?: 1) } }
        val byChance: List<Boolean> = cards.map { it.achievement == null }
        val unlockedAt = arrayOfNulls<Long>(total)
        val locked = (0 until total).toMutableList()
        var count = 0

        fun unlock(index: Int, at: Long) {
            if (unlockedAt[index] != null) return
            unlockedAt[index] = at
            count++
            locked.remove(index)
        }

        /** One random card; a drawn saint becomes the saint whose memorial comes next */
        fun draw(today: Int, generator: SeededGenerator): Int? {
            var pool = locked.filter { byChance[it] }
            if (pool.isEmpty()) pool = locked.toList()
            if (pool.isEmpty()) return null
            val index = pool[(generator.next() % pool.size.toULong()).toInt()]
            if (memorial[index] == null) return index
            // The first of the smallest distance, as Swift's min(by:)
            var best: Int? = null
            var bestDistance = Int.MAX_VALUE
            for (i in pool) {
                val m = memorial[i] ?: continue
                val distance = (m - today + 365) % 365
                if (distance < bestDistance) { best = i; bestDistance = distance }
            }
            return best ?: index
        }

        // The prayer days and the achievements, in the order they happened
        val days = PrayerLog.prayerDays(log).sorted()
        val events = days.mapIndexed { offset, day ->
            day.atStartOfDay(zone).toInstant().toEpochMilli() to (UnlockEvent.PrayerDay(offset + 1) as UnlockEvent)
        }.toMutableList()
        for (status in achievements.values) {
            if (!Achievements.bringsCards(status)) continue
            status.unlockedAt?.let { events += it to UnlockEvent.AchievementEvent(status.achievement.id) }
        }
        events.sortWith(compareBy({ it.first }, { it.second.order }))

        for ((date, event) in events) {
            if (locked.isEmpty()) break
            val local = Instant.ofEpochMilli(date).atZone(zone).toLocalDate()
            val generator = SeededGenerator(local, event.salt)
            val today = dayOfYear(local.monthValue, local.dayOfMonth)
            when (event) {
                is UnlockEvent.PrayerDay -> {
                    val before = count
                    // The saint of the day
                    for (index in locked.toList()) if (byChance[index] && memorial[index] == today) unlock(index, date)
                    val quota = (total * minOf(event.number, DAYS_TO_COMPLETE) + DAYS_TO_COMPLETE - 1) / DAYS_TO_COMPLETE
                    val target = maxOf(quota, before + 1)
                    while (count < target) unlock(draw(today, generator) ?: break, date)
                }
                is UnlockEvent.AchievementEvent -> {
                    for (index in locked.toList()) if (cards[index].achievement == event.id) unlock(index, date)
                    repeat(BONUS_PER_ACHIEVEMENT) { unlock(draw(today, generator) ?: return@repeat, date) }
                }
            }
        }
        return buildMap { unlockedAt.forEachIndexed { index, at -> if (at != null) put(cards[index].id, at) } }
    }

    /** Day of a non-leap year (0–364); 29 February counts as 1 March */
    private val monthStarts = intArrayOf(0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334)
    fun dayOfYear(month: Int, day: Int): Int = minOf(monthStarts[month.coerceIn(1, 12) - 1] + day - 1, 364)

    /** The saints of the collection whose memorial falls on that day */
    fun saintsRemembered(context: Context, date: LocalDate): List<Card> {
        val today = dayOfYear(date.monthValue, date.dayOfMonth)
        return cards(context, CardCategory.SAINTS).filter { card -> card.month?.let { dayOfYear(it, card.day ?: 1) } == today }
    }
}

/** FNV-1a of a text – stable from launch to launch, the same as on iOS */
fun fnv1a(text: String): ULong =
    text.encodeToByteArray().fold(0xCBF29CE484222325UL) { hash, byte -> (hash xor byte.toUByte().toULong()) * 0x100000001B3UL }

// MARK: - The draw

/** A small random generator (SplitMix64) seeded by the date, so that every device draws the same cards */
class SeededGenerator(seed: ULong) {
    private var state = seed

    constructor(day: LocalDate, salt: ULong) :
        this((day.year * 10_000 + day.monthValue * 100 + day.dayOfMonth).toULong() * 0x9E3779B97F4A7C15UL xor salt)

    fun next(): ULong {
        state += 0x9E3779B97F4A7C15UL
        var z = state
        z = (z xor (z shr 30)) * 0xBF58476D1CE4E5B9UL
        z = (z xor (z shr 27)) * 0x94D049BB133111EBUL
        return z xor (z shr 31)
    }

    /** A number in 0..<1 */
    fun unit(): Float = (next() % 10_000UL).toFloat() / 10_000f
}
