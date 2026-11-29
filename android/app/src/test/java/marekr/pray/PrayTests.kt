package marekr.pray

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import java.time.LocalDate

class AdditionsTests {
    /** Expected values computed with the Swift code of the iOS app */
    @Test fun drawMatchesIOS() {
        assertEquals(2, RosaryAdditions.draw("joyfull_1", 1764445000123, 3))
        assertEquals(1, RosaryAdditions.draw("glorious_5", 1700000000000, 3))
        assertEquals(0, RosaryAdditions.draw("sorrowful_3", 42, 3))
    }

    @Test fun composeFullAndShort() {
        val hailMary = "Hail Mary, full of grace. The Lord is with thee. Blessed art thou amongst women, " +
            "And blessed is the fruit of thy womb, Jesus. Holy Mary, Mother of God."
        assertEquals(
            "Hail Mary, full of grace. The Lord is with thee. Blessed art thou amongst women, And blessed is the " +
                "fruit of thy womb, Jesus, who rose from the dead. Holy Mary, Mother of God.",
            RosaryAdditions.compose(hailMary, "who rose from the dead", AppLanguage.ENGLISH),
        )
        assertEquals(
            "Hail Mary, full of grace. The Lord is with thee. Blessed art thou amongst women, And blessed is the " +
                "fruit of thy womb, Jesus, who rose from the dead.",
            RosaryAdditions.compose(hailMary, "who rose from the dead", AppLanguage.ENGLISH, includesRest = false),
        )
    }

    @Test fun germanAnchorIsRewritten() {
        val (first, rest) = RosaryAdditions.split("und gebenedeit ist die Frucht deines Leibes Jesu. Heilige Maria", AppLanguage.GERMAN)!!
        assertEquals("und gebenedeit ist die Frucht deines Leibes, Jesus", first)
        assertEquals("Heilige Maria", rest)
    }

    @Test fun shortFormKeepsTenthBead() {
        assert(!RosaryAdditions.includesRest(1, 9, RosaryAdditions.Form.SHORT))
        assert(RosaryAdditions.includesRest(1, 10, RosaryAdditions.Form.SHORT))
        assert(RosaryAdditions.includesRest(null, 2, RosaryAdditions.Form.SHORT))
    }
}

class ModelsTests {
    @Test fun rosaryHas81Steps() {
        val session = Sessions.rosary(MysterySet.JOYFULL)
        assertEquals(81, session.steps.size)
        assertEquals(7, session.sections.size)
        assertEquals("3/10", session.beadLabel(session.steps[12]))
        assertNull(session.beadLabel(session.steps[20]))
    }

    @Test fun mysteriesOfTheDay() {
        // 2026-11-29 is a Sunday
        assertEquals(MysterySet.GLORIOUS, MysterySet.forDay(LocalDate.of(2026, 11, 29)))
        assertEquals(MysterySet.LUMINOUS, MysterySet.forDay(LocalDate.of(2026, 11, 26)))
    }

    @Test fun pompeianDayNeedsThreeParts() {
        var p = PompeianProgress()
        p = p.completing(MysterySet.JOYFULL).completing(MysterySet.SORROWFUL)
        assertEquals(1, p.day)
        p = p.completing(MysterySet.GLORIOUS)
        assertEquals(2, p.day)
        assertEquals(emptyList<String>(), p.done)
    }

    @Test fun streakCountsUpToYesterday() {
        val today = LocalDate.of(2026, 11, 29)
        val days = setOf(today.minusDays(1), today.minusDays(2), today.minusDays(4))
        assertEquals(2, PrayerLog.streak(days, today))
        assertEquals(0, PrayerLog.streak(setOf(today.minusDays(2)), today))
    }

    @Test fun titleCasing() {
        assertEquals("Koronka do Miłosierdzia Bożego", Localizer.titleCased("koronka do miłosierdzia bożego", AppLanguage.POLISH))
        assertEquals("İsa", Localizer.titleCased("isa", AppLanguage.TURKISH))
    }
}

class AchievementsTests {
    private val zone = java.time.ZoneId.of("Europe/Warsaw")

    private fun entry(id: String, day: LocalDate, hour: Int): PrayerLogEntry {
        val millis = day.atTime(hour, 0).atZone(zone).toInstant().toEpochMilli()
        return PrayerLogEntry(date = millis, sessionId = id, startedAt = millis)
    }

    @Test fun chapletAtThreeAndStreak() {
        val start = LocalDate.of(2026, 10, 1)
        val log = (0 until 3).map { entry("chaplet", start.plusDays(it.toLong()), 15) } +
            entry("rosary.joyfull", start, 6) + entry("additions.glorious", start, 22)
        val result = Achievements.evaluate(log, zone)
        assert(result.getValue("first").isUnlocked)
        assert(result.getValue("chaplet_hour").isUnlocked)
        assert(result.getValue("streak_3").isUnlocked)
        assert(result.getValue("morning").isUnlocked)
        assert(result.getValue("evening").isUnlocked)
        assertEquals(2, result.getValue("all_mysteries").value)
        assertEquals(2, result.getValue("october").value)
        // Rosary (also with additions) and chaplet on the same day – two of three kinds
        assertEquals(2, result.getValue("trio").value)
    }
}
