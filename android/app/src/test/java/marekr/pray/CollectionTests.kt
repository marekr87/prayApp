package marekr.pray

import org.junit.Assert.assertEquals
import org.junit.Test
import java.io.File
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

class CollectionTests {
    private val zone = ZoneId.of("Europe/Warsaw")

    /** The JSON files shared with iOS (the unit tests run from android/app) */
    private val cards: List<Card> = CardCategory.entries.flatMap { category ->
        CardCollection.parse(category, File("../../pray/Resources/${category.rawValue}.json").readText())
    }

    /** Expected values computed with the Swift code of the iOS app */
    @Test fun generatorMatchesIOS() {
        val generator = SeededGenerator(12345UL)
        assertEquals(2454886589211414944UL, generator.next())
        assertEquals(3778200017661327597UL, generator.next())
        assertEquals(2129987582804546112UL, fnv1a("saints:joseph"))
    }

    /** The same history brings the same cards as on iOS */
    @Test fun unlocksMatchIOS() {
        val log = listOf(1 to 5, 1 to 6, 3 to 19, 8 to 15, 12 to 6, 12 to 7).map { (month, day) ->
            PrayerLogEntry(date = LocalDate.of(2026, month, day).atTime(10, 0).atZone(zone).toInstant().toEpochMilli(),
                sessionId = "rosary.joyfull")
        }
        assertEquals(578, cards.size)
        val unlocks = CardCollection.unlocks(log, emptyMap(), cards, zone)
        val lines = unlocks.entries.sortedWith(compareBy({ it.value }, { it.key })).map {
            val date = Instant.ofEpochMilli(it.value).atZone(zone)
            "${date.monthValue} ${date.dayOfMonth} ${it.key}"
        }
        assertEquals(EXPECTED, lines)
    }

    companion object {
        val EXPECTED = listOf(
            "1 5 popes:p_alexander1",
            "1 5 popes:p_stephen9",
            "1 6 popes:p_paul1",
            "1 6 saints:raymond_penyafort",
            "3 19 saints:joseph",
            "8 15 bible_people:elisha",
            "8 15 bible_people:philip_deacon",
            "12 6 saints:nicholas",
            "12 7 saints:ambrose",
            "12 7 saints:juan_diego",
        )
    }
}
