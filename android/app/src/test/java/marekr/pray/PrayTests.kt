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

    /** The default language is the first supported one from the phone settings, otherwise English */
    @Test fun defaultLanguageFollowsSystem() {
        assertEquals(AppLanguage.POLISH, AppLanguage.fromSystem(listOf("pl-PL")))
        assertEquals(AppLanguage.PORTUGUESE, AppLanguage.fromSystem(listOf("pt-BR", "en-US")))
        assertEquals(AppLanguage.GERMAN, AppLanguage.fromSystem(listOf("ja-JP", "de-DE")))
        assertEquals(AppLanguage.ENGLISH, AppLanguage.fromSystem(listOf("ja-JP")))
        assertEquals(AppLanguage.ENGLISH, AppLanguage.fromSystem(emptyList()))
    }

    /** The system language comes first in the lists, every language exactly once */
    @Test fun systemLanguageIsFirst() {
        val ordered = AppLanguage.ordered(AppLanguage.GERMAN)
        assertEquals(AppLanguage.GERMAN, ordered.first())
        assertEquals(AppLanguage.entries.toSet(), ordered.toSet())
        assertEquals(AppLanguage.entries.size, ordered.size)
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

class RoseTests {
    @Test fun twentyMysteriesAroundTheCircle() {
        assertEquals(20, RoseMystery.all.size)
        assertEquals(RoseMystery(MysterySet.LUMINOUS, 1), RoseMystery.all[5])
        assertEquals(RoseMystery.all[0], RoseMystery.at(20))
        assertEquals(RoseMystery.all[19], RoseMystery.at(-1))
        RoseMystery.all.forEach { assertEquals(it, RoseMystery.fromId(it.id)) }
        assertNull(RoseMystery.fromId("sorrowful.6"))
    }

    @Test fun changeDays() {
        // November 2026 starts on a Sunday
        assertEquals(LocalDate.of(2026, 11, 1), RoseChangeDay.FIRST_SUNDAY.dateInMonthOf(LocalDate.of(2026, 11, 20)))
        assertEquals(LocalDate.of(2026, 11, 7), RoseChangeDay.FIRST_SATURDAY.dateInMonthOf(LocalDate.of(2026, 11, 20)))
        // The days before the first Saturday belong to the October period
        assertEquals(LocalDate.of(2026, 10, 3), RoseChangeDay.FIRST_SATURDAY.periodStart(LocalDate.of(2026, 11, 6)))
        assertEquals(LocalDate.of(2026, 11, 7), RoseChangeDay.FIRST_SATURDAY.nextChange(LocalDate.of(2026, 11, 6)))
    }

    @Test fun mysteryMovesOnAtTheChangeDayAndComesBackAfterTwenty() {
        val joined = LocalDate.of(2026, 10, 10)
        val third = RoseMystery(MysterySet.SORROWFUL, 3)
        val rose = RoseMembership.join(third, RoseChangeDay.FIRST_SUNDAY, "", "", joined)
        val change = LocalDate.of(2026, 11, 1)
        assertEquals(third, rose.mystery(change.minusDays(1)))
        assertEquals(RoseMystery(MysterySet.SORROWFUL, 4), rose.mystery(change))
        assertEquals(2, rose.monthInCycle(change))
        val later = RoseChangeDay.FIRST_SUNDAY.dateInMonthOf(joined.plusMonths(20))
        assertEquals(third, rose.mystery(later))
        assertEquals(1, rose.monthInCycle(later))
    }

    @Test fun rosterHandsOutConsecutiveMysteries() {
        val rose = RoseMembership.join(RoseMystery.all[0], RoseChangeDay.FIRST_DAY, "", "", LocalDate.of(2026, 11, 5))
            .copy(roster = listOf("Anna", "Jan"))
            .withRosterFirstMystery(RoseMystery.all[19], LocalDate.of(2026, 11, 5))
        assertEquals(RoseMystery.all[19], rose.rosterMystery(0, LocalDate.of(2026, 11, 5)))
        assertEquals(RoseMystery.all[0], rose.rosterMystery(1, LocalDate.of(2026, 11, 5)))
        assertEquals(RoseMystery.all[1], rose.rosterMystery(1, LocalDate.of(2026, 12, 1)))
    }
}

class LockScreenTests {
    @Test fun shortTextStaysWhole() {
        assertEquals(listOf("Amen."), PrayerTextParts.split("Amen."))
    }

    @Test fun longTextSplitsIntoSimilarPartsWithoutBreakingWords() {
        val text = (1..60).joinToString(" ") { if (it % 9 == 0) "słowo$it." else "słowo$it" }
        val parts = PrayerTextParts.split(text)
        assert(parts.size > 1)
        assert(parts.all { it.length <= PrayerTextParts.MAX_LENGTH })
        assertEquals(text, parts.joinToString(" "))
    }
}

class AccessibilityTests {
    @Test fun boldMakesEveryWeightHeavier() {
        org.junit.Assert.assertEquals(androidx.compose.ui.text.font.FontWeight.SemiBold, bolder(androidx.compose.ui.text.font.FontWeight.Normal))
        org.junit.Assert.assertEquals(androidx.compose.ui.text.font.FontWeight.Bold, bolder(androidx.compose.ui.text.font.FontWeight.SemiBold))
        org.junit.Assert.assertEquals(androidx.compose.ui.text.font.FontWeight.ExtraBold, bolder(androidx.compose.ui.text.font.FontWeight.Bold))
    }

    /** Restoring the factory settings also clears the accessibility settings */
    @Test fun factoryKeysIncludeAccessibility() {
        org.junit.Assert.assertTrue(Settings.FACTORY_KEYS.containsAll(AccessibilityKeys.ALL))
        org.junit.Assert.assertTrue(1f in AccessibilityKeys.TEXT_SCALE_RANGE && 1f in AccessibilityKeys.SPEECH_RATE_RANGE)
    }
}
