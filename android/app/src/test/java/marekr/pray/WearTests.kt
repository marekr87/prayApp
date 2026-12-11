package marekr.pray

import marekr.pray.wear.FinishedPrayer
import marekr.pray.wear.WearSnapshot
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class WearTests {
    private val snapshot = WearSnapshot(
        days = mapOf(20_000L to "luminous"),
        sections = listOf(WearSnapshot.Section("chaplet", "Koronka", null, "chaplet", 0xFFDD4444.toInt(), listOf("chaplet"))),
        prayers = listOf(WearSnapshot.Prayer("chaplet", "Koronka", null, "chaplet", 0xFFDD4444.toInt(),
            listOf(WearSnapshot.Step("Ojcze nasz", 0), WearSnapshot.Step("Zdrowaś Maryjo", 1, beadTotal = 10, beadFilled = 3)))),
        texts = listOf("Ojcze nasz…", "Zdrowaś Maryjo…"),
        words = mapOf("next" to "Dalej"),
        streakLastDay = 20_000L, streakLength = 5, streakGraceDay = 20_001L,
    )

    @Test fun snapshotRoundTrip() {
        assertEquals(snapshot, WearSnapshot.decode(WearSnapshot.encode(snapshot)))
        assertNull(WearSnapshot.decode(byteArrayOf(1, 2, 3)))
    }

    @Test fun finishedRoundTrip() {
        val finished = FinishedPrayer("rosary.glorious", 1_000L, 2_000L)
        assertEquals(finished, FinishedPrayer.decode(finished.encode()))
    }

    /** The streak on the watch follows the phone: today, yesterday, or yesterday protected */
    @Test fun streakOnTheWatch() {
        assertEquals(5, snapshot.streak(20_000L))
        assertEquals(5, snapshot.streak(20_001L))
        assertEquals(5, snapshot.streak(20_002L))
        assertEquals(0, snapshot.streak(20_003L))
    }
}
