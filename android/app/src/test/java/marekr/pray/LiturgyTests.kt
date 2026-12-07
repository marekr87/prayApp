package marekr.pray

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.jsonObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import java.time.LocalDate

/** The same dates as LiturgyTests on iOS */
class LiturgyTests {
    private fun d(year: Int, month: Int, day: Int) = LocalDate.of(year, month, day)

    @Test fun easter() {
        listOf(d(2024, 3, 31), d(2025, 4, 20), d(2026, 4, 5), d(2027, 3, 28), d(2028, 4, 16), d(2038, 4, 25))
            .forEach { assertEquals(it, Liturgy.easter(it.year)) }
        assertEquals(d(2026, 5, 24), Liturgy.pentecost(2026))
    }

    /** The Regina Caeli from Easter Sunday to Pentecost, inclusive */
    @Test fun easterSeason() {
        assertFalse(Liturgy.isEasterSeason(d(2026, 4, 4)))
        assertTrue(Liturgy.isEasterSeason(d(2026, 4, 5)))
        assertTrue(Liturgy.isEasterSeason(d(2026, 5, 24)))
        assertFalse(Liturgy.isEasterSeason(d(2026, 5, 25)))
        assertFalse(Liturgy.isEasterSeason(d(2026, 12, 25)))
    }

    @Test fun movableFeasts() {
        assertEquals(d(2026, 11, 29), Liturgy.firstSundayOfAdvent(2026))
        assertEquals(d(2027, 11, 28), Liturgy.firstSundayOfAdvent(2027))
        assertEquals(d(2022, 11, 27), Liturgy.firstSundayOfAdvent(2022))  // Christmas on Sunday
        assertEquals(d(2023, 12, 3), Liturgy.firstSundayOfAdvent(2023))   // Christmas on Monday
        assertEquals(d(2026, 11, 22), Liturgy.Feast.CHRIST_THE_KING.date(2026))
        assertEquals(d(2026, 2, 18), Liturgy.Feast.ASH_WEDNESDAY.date(2026))
        assertEquals(d(2026, 6, 4), Liturgy.Feast.CORPUS_CHRISTI.date(2026))
        assertEquals(d(2026, 4, 12), Liturgy.Feast.DIVINE_MERCY.date(2026))
        assertEquals(d(2026, 1, 11), Liturgy.baptismOfTheLord(2026))
        assertEquals(d(2019, 1, 13), Liturgy.baptismOfTheLord(2019))  // 6 January on Sunday
    }

    @Test fun seasons() {
        assertEquals(Liturgy.Season.CHRISTMAS, Liturgy.season(d(2026, 1, 5)))
        assertEquals(Liturgy.Season.ORDINARY, Liturgy.season(d(2026, 1, 12)))
        assertEquals(Liturgy.Season.LENT, Liturgy.season(d(2026, 2, 18)))
        assertEquals(Liturgy.Season.TRIDUUM, Liturgy.season(d(2026, 4, 2)))
        assertEquals(Liturgy.Season.EASTER, Liturgy.season(d(2026, 4, 5)))
        assertEquals(Liturgy.Season.EASTER, Liturgy.season(d(2026, 5, 24)))
        assertEquals(Liturgy.Season.ORDINARY, Liturgy.season(d(2026, 5, 25)))
        assertEquals(Liturgy.Season.ADVENT, Liturgy.season(d(2026, 11, 29)))
        assertEquals(Liturgy.Season.CHRISTMAS, Liturgy.season(d(2026, 12, 25)))
    }

    @Test fun feastsOfADayAndUpcoming() {
        assertEquals(listOf(Liturgy.Feast.IMMACULATE_CONCEPTION), Liturgy.feasts(d(2026, 12, 8)))
        assertTrue(Liturgy.feasts(d(2026, 12, 9)).isEmpty())
        val next = Liturgy.upcoming(d(2026, 12, 6), 4)
        assertEquals(listOf(Liturgy.Feast.IMMACULATE_CONCEPTION, Liturgy.Feast.CHRISTMAS, Liturgy.Feast.ST_STEPHEN,
            Liturgy.Feast.MARY_MOTHER_OF_GOD), next.map { it.first })
        assertEquals(d(2027, 1, 1), next.last().second)
    }

    @Test fun divineMercyNovena() {
        assertFalse(Liturgy.isDivineMercyNovena(d(2026, 4, 2)))
        assertTrue(Liturgy.isDivineMercyNovena(d(2026, 4, 3)))
        assertTrue(Liturgy.isDivineMercyNovena(d(2026, 4, 11)))
        assertFalse(Liturgy.isDivineMercyNovena(d(2026, 4, 12)))
    }

    /** Every text of the calendar and the Angelus in every language (extras.json) */
    @Test fun textsExistInEveryLanguage() {
        val extras = Json.parseToJsonElement(File("src/main/assets/extras.json").readText()).jsonObject
        val keys = Liturgy.Season.entries.map { it.titleKey } + Liturgy.Feast.entries.map { it.titleKey } +
            listOf("ui_liturgy", "ui_liturgy_upcoming", "ui_liturgy_suggested", "ui_liturgy_hint",
                "lit_tip_mercy_novena", "lit_tip_friday", "lit_tip_october", "lit_tip_may", "lit_tip_angelus", "lit_tip_regina",
                "ui_angelus_reminder", "ui_angelus_hint", "ui_prayers", "ui_no_voice_latin_title", "notif_angelus_body", "notif_regina_body",
                "text_regina_caeli", "ui_angelus_english_note", "guide_liturgy_t", "guide_liturgy_b")
        for (key in keys) for (language in AppLanguage.entries) {
            val texts = extras[key] as? JsonObject
            assertTrue("$key [${language.code}]", texts?.containsKey(language.code) == true)
        }
    }

    /** Official texts for every language except Turkish, each with its source */
    @Test fun angelusTexts() {
        val all = Json.decodeFromString<Map<String, AngelusTexts.Language>>(File("../../pray/Resources/angelus.json").readText())
        for (language in AppLanguage.entries) {
            assertEquals(language.code, language != AppLanguage.TURKISH, language.code in all)
        }
        for ((code, entry) in all) {
            assertTrue(code, entry.source.isNotEmpty())
            assertTrue(code, entry.angelus.versicles.size == 4 && entry.angelus.versicles.all { it.size == 2 })
            assertTrue(code, entry.angelus.collect.isNotEmpty() && entry.regina.antiphon.isNotEmpty())
        }
    }

    /** The second days of the feasts, in every language */
    @Test fun easterMondayAndSaintStephen() {
        assertEquals(listOf(Liturgy.Feast.EASTER_MONDAY), Liturgy.feasts(d(2026, 4, 6)))
        assertEquals(listOf(Liturgy.Feast.ST_STEPHEN), Liturgy.feasts(d(2026, 12, 26)))
    }

    /** In Polish: the calendar of the Church in Poland */
    @Test fun polishCalendar() {
        val pl = AppLanguage.POLISH
        assertEquals(listOf(Liturgy.Feast.ASCENSION), Liturgy.feasts(d(2026, 5, 17), pl))
        assertTrue(Liturgy.feasts(d(2026, 5, 14), pl).isEmpty())
        assertEquals(listOf(Liturgy.Feast.ASCENSION), Liturgy.feasts(d(2026, 5, 14)))
        assertEquals(listOf(Liturgy.Feast.OUR_LADY_QUEEN_OF_POLAND), Liturgy.feasts(d(2026, 5, 3), pl))
        assertTrue(Liturgy.feasts(d(2026, 5, 3), AppLanguage.GERMAN).isEmpty())
        assertEquals(listOf(Liturgy.Feast.OUR_LADY_OF_CZESTOCHOWA), Liturgy.feasts(d(2026, 8, 26), pl))
        assertEquals(listOf(Liturgy.Feast.ST_STANISLAUS), Liturgy.feasts(d(2026, 5, 8), pl))
        assertEquals(listOf(Liturgy.Feast.ST_ADALBERT), Liturgy.feasts(d(2026, 4, 23), pl))
        assertEquals(d(2025, 4, 28), Liturgy.Feast.ST_ADALBERT.date(2025, pl))
    }

    /** Solemnities moved by the rules of the calendar */
    @Test fun transferredSolemnities() {
        assertEquals(d(2024, 4, 8), Liturgy.Feast.ANNUNCIATION.date(2024))
        assertEquals(d(2035, 3, 17), Liturgy.Feast.ST_JOSEPH.date(2035))
        assertEquals(d(2028, 3, 20), Liturgy.Feast.ST_JOSEPH.date(2028))
        assertEquals(d(2026, 3, 25), Liturgy.Feast.ANNUNCIATION.date(2026))
    }
}
