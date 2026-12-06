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
import java.time.ZoneId

/** The same cases as YearSummaryTests on iOS */
class YearSummaryTests {
    private val zone = ZoneId.of("Europe/Warsaw")

    private fun at(y: Int, m: Int, d: Int, h: Int = 20) = LocalDate.of(y, m, d).atTime(h, 0).atZone(zone).toInstant().toEpochMilli()

    private fun entry(id: String, date: Long, timeUnknown: Boolean = false) =
        PrayerLogEntry(date = date, sessionId = id, startedAt = date, timeUnknown = if (timeUnknown) true else null)

    @Test fun countsOnlyTheChosenYear() {
        val log = listOf(
            entry("rosary.joyfull", at(2026, 3, 1)), entry("additions.joyfull", at(2026, 3, 2)),
            entry("chaplet", at(2026, 3, 3, 15)), entry("pompeian.glorious", at(2026, 3, 4)),
            entry("rose.abc", at(2026, 7, 1)), entry("rosary.sorrowful", at(2025, 12, 31)),
        )
        val s = YearSummary.make(2026, log, emptyList(), zone)
        assertEquals(5, s.prayers)
        assertEquals(listOf(2, 1, 1, 1), listOf(s.rosaries, s.chaplets, s.pompeianParts, s.roseDecades))
        assertEquals(MysterySet.JOYFULL, s.topMysteries)
        assertEquals(3, s.busiestMonth)
        assertEquals(YearSummary.TimeOfDay.EVENING, s.timeOfDay)
        assertEquals(5, s.prayerDays)
        assertEquals(4, s.longestStreak)
    }

    /** The longest run of days, with two prayers on one day counted once */
    @Test fun longestStreak() {
        val log = listOf(at(2026, 1, 1), at(2026, 1, 2), at(2026, 1, 2, 8), at(2026, 1, 5), at(2026, 1, 6), at(2026, 1, 7))
            .map { entry("chaplet", it) }
        assertEquals(3, YearSummary.make(2026, log, emptyList(), zone).longestStreak)
    }

    /** Prayers added afterwards without a time do not decide the time of day */
    @Test fun timeOfDayIgnoresUnknownTimes() {
        val log = listOf(entry("chaplet", at(2026, 5, 1, 7)),
            entry("chaplet", at(2026, 5, 2, 12), timeUnknown = true), entry("chaplet", at(2026, 5, 3, 12), timeUnknown = true))
        assertEquals(YearSummary.TimeOfDay.MORNING, YearSummary.make(2026, log, emptyList(), zone).timeOfDay)
    }

    @Test fun answeredIntentionsOfTheYear() {
        val intentions = listOf(PrayerIntention(text = "a", answered = at(2026, 4, 1)),
            PrayerIntention(text = "b", answered = at(2025, 4, 1)), PrayerIntention(text = "c"))
        assertEquals(1, YearSummary.make(2026, emptyList(), intentions, zone).answeredIntentions)
    }

    /** The invitation on the home screen: December to mid-January, about the ending/past year */
    @Test fun season() {
        assertTrue(YearSummary.isSeason(LocalDate.of(2026, 12, 1)))
        assertTrue(YearSummary.isSeason(LocalDate.of(2027, 1, 15)))
        assertFalse(YearSummary.isSeason(LocalDate.of(2027, 1, 16)))
        assertFalse(YearSummary.isSeason(LocalDate.of(2026, 11, 30)))
        assertEquals(2026, YearSummary.seasonYear(LocalDate.of(2026, 12, 20)))
        assertEquals(2026, YearSummary.seasonYear(LocalDate.of(2027, 1, 5)))
    }

    @Test fun textsExistInEveryLanguage() {
        val extras = Json.parseToJsonElement(File("src/main/assets/extras.json").readText()).jsonObject
        val keys = listOf("ui_year_summary", "ui_year_summary_title", "ui_year_summary_home_hint", "ui_year", "ui_year_empty",
            "ui_year_prayers", "ui_year_rosaries", "ui_year_chaplets", "ui_year_pompeian", "ui_year_rose",
            "ui_year_longest_streak", "ui_year_answered", "ui_year_top_mysteries", "ui_year_time_of_day",
            "ui_year_busiest_month", "guide_year_t", "guide_year_b", "guide_intentions_t", "guide_intentions_b") +
            YearSummary.TimeOfDay.entries.map { it.titleKey }
        for (key in keys) for (language in AppLanguage.entries) {
            assertTrue("$key [${language.code}]", (extras[key] as? JsonObject)?.containsKey(language.code) == true)
        }
    }
}
