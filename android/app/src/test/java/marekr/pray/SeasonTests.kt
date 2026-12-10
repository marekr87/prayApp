package marekr.pray

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.LocalDate
import java.time.ZoneId

private fun entry(day: LocalDate, sessionId: String = "rosary.joyfull", hour: Int = 10) = PrayerLogEntry(
    date = day.atTime(hour, 0).atZone(ZoneId.systemDefault()).toInstant().toEpochMilli(),
    sessionId = sessionId,
)

class StreakGraceTests {
    private val march = LocalDate.of(2027, 3, 10)

    @Test fun oneMissedDayAMonthIsProtected() {
        // 8, 9, (10 missed), 11 → a run of four
        val days = setOf(march.minusDays(2), march.minusDays(1), march.plusDays(1))
        assertEquals(4, PrayerLog.streak(days, march.plusDays(1)))
    }

    @Test fun secondMissedDayInTheSameMonthBreaks() {
        val days = setOf(march.minusDays(4), march.minusDays(2), march)
        assertEquals(3, PrayerLog.streak(days, march))
    }

    @Test fun beforeTheStartNothingIsProtected() {
        val day = LocalDate.of(2026, 12, 10)
        assertEquals(1, PrayerLog.streak(setOf(day.minusDays(2), day), day))
    }

    @Test fun yesterdayMissedKeepsTheStreak() {
        // Prayed on the 8th and 9th, today is the 11th: the 10th is protected
        assertEquals(2, PrayerLog.streak(setOf(march.minusDays(2), march.minusDays(1)), march.plusDays(1)))
    }
}

class ChallengesTests {
    @Test fun seasons() {
        val lent = Challenges.challenge(Challenge.Kind.LENT, 2027)
        assertEquals(LocalDate.of(2027, 2, 10), lent.start)
        assertEquals(LocalDate.of(2027, 3, 27), lent.end)
        val advent = Challenges.challenge(Challenge.Kind.ADVENT, 2026)
        assertEquals(LocalDate.of(2026, 11, 29), advent.start)
        assertEquals(26, advent.target)
        assertEquals(Challenge.Kind.ADVENT, Challenges.current(LocalDate.of(2026, 12, 10))?.kind)
        assertNull(Challenges.current(LocalDate.of(2026, 7, 1)))
    }

    @Test fun mayCountsRosaryAndLitany() {
        val may = Challenges.challenge(Challenge.Kind.MAY, 2027)
        val log = (1..31).map { entry(LocalDate.of(2027, 5, it), if (it % 2 == 0) "litany.loreto" else "rosary.glorious") }
        assertNotNull(Challenges.completion(may, log))
        assertNull(Challenges.completion(may, log.drop(1)))
        assertFalse(Challenge.Kind.MAY.counts("chaplet"))
    }

    @Test fun challengeUnlocksItsAchievement() {
        val log = (1..31).map { entry(LocalDate.of(2026, 10, it)) }
        assertTrue(Achievements.evaluate(log).getValue("challenge_october").isUnlocked)
    }
}

class NewAchievementsTests {
    @Test fun angelusAtNoonAndFeasts() {
        val log = listOf(
            entry(LocalDate.of(2026, 12, 25), "angelus", hour = 12),
            entry(LocalDate.of(2027, 3, 26), WayOfTheCross.SESSION_ID),
        )
        val statuses = Achievements.evaluate(log)
        assertTrue(statuses.getValue("angelus_noon").isUnlocked)
        assertTrue(statuses.getValue("christmas").isUnlocked)
        assertTrue(statuses.getValue("good_friday").isUnlocked)
        assertFalse(statuses.getValue("easter").isUnlocked)
    }

    @Test fun laterAchievementsBringCardsOnlyAfterTheStart() {
        val statuses = Achievements.evaluate(listOf(entry(LocalDate.of(2026, 12, 25), "angelus", hour = 12)))
        assertTrue(Achievements.bringsCards(statuses.getValue("first")))
        assertFalse(Achievements.bringsCards(statuses.getValue("angelus_first")))
    }
}

class LitanyTests {
    @Test fun cardTextGroupsResponses() {
        val text = LitanyTexts.cardText(listOf(listOf("A,", "have mercy."), listOf("B,", "have mercy."), listOf("C,", "pray for us.")))
        assertEquals("A,\nB,\n– have mercy.\nC,\n– pray for us.", text)
    }
}

class ReviewPromptTests {
    @Test fun rules() {
        assertTrue(ReviewPrompt.shouldAsk(7, 3, "1.3", null, null))
        assertFalse(ReviewPrompt.shouldAsk(6, 3, "1.3", null, null))
        assertFalse(ReviewPrompt.shouldAsk(7, 3, "1.3", "1.3", null))
        assertFalse(ReviewPrompt.shouldAsk(7, 3, "1.3", "1.2", 0L, now = 100L * 86_400_000L))
        assertTrue(ReviewPrompt.shouldAsk(7, 3, "1.3", "1.2", 0L, now = 120L * 86_400_000L))
    }
}
