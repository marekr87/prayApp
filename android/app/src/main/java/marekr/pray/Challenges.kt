package marekr.pray

import androidx.compose.ui.graphics.Color
import java.time.LocalDate
import java.time.ZoneId

// MARK: - Seasonal challenges

/**
 * A challenge for a season of the year: Advent and Lent with a prayer every day, May with the
 * rosary or the Litany of Loreto, October with the rosary. Shown on Home while the season lasts;
 * completing one unlocks its achievement. Everything is worked out from the prayer log (as on iOS).
 */
data class Challenge(
    val kind: Kind,
    /** The first and the last day of the season */
    val start: LocalDate,
    val end: LocalDate,
    /** How many days with prayer complete it */
    val target: Int,
) {
    enum class Kind(val tint: Color) {
        ADVENT(Color(0.48f, 0.30f, 0.66f)),
        LENT(Color(0.48f, 0.30f, 0.66f)),
        MAY(Color(0.35f, 0.65f, 0.95f)),
        OCTOBER(Color(0.55f, 0.45f, 0.95f));

        val rawValue: String get() = name.lowercase()
        val titleKey: String get() = "challenge_$rawValue"
        val descKey: String get() = "challenge_${rawValue}_desc"
        val achievementId: String get() = "challenge_$rawValue"

        /** Which prayers count for this challenge */
        fun counts(sessionId: String): Boolean = when (this) {
            ADVENT, LENT -> true
            MAY -> SessionInfo.isRosary(sessionId) || sessionId == Litany.LORETO.sessionId
            OCTOBER -> SessionInfo.isRosary(sessionId)
        }
    }

    fun contains(day: LocalDate): Boolean = !day.isBefore(start) && !day.isAfter(end)
}

object Challenges {
    /** The challenge of a kind in a year (Advent: the one that starts in that year) */
    fun challenge(kind: Challenge.Kind, year: Int): Challenge = when (kind) {
        Challenge.Kind.ADVENT -> {
            val start = Liturgy.firstSundayOfAdvent(year)
            val end = LocalDate.of(year, 12, 24)
            Challenge(kind, start, end, (end.toEpochDay() - start.toEpochDay()).toInt() + 1)
        }
        // From Ash Wednesday to Holy Saturday; the forty days of Lent
        Challenge.Kind.LENT -> {
            val easter = Liturgy.easter(year)
            Challenge(kind, easter.minusDays(46), easter.minusDays(1), 40)
        }
        Challenge.Kind.MAY -> Challenge(kind, LocalDate.of(year, 5, 1), LocalDate.of(year, 5, 31), 31)
        Challenge.Kind.OCTOBER -> Challenge(kind, LocalDate.of(year, 10, 1), LocalDate.of(year, 10, 31), 31)
    }

    /** The challenge going on that day, if any */
    fun current(today: LocalDate = LocalDate.now()): Challenge? =
        Challenge.Kind.entries.map { challenge(it, today.year) }.firstOrNull { it.contains(today) }

    /** The prayers that count for the challenge, by the day they were prayed on */
    fun entriesByDay(challenge: Challenge, log: List<PrayerLogEntry>, zone: ZoneId = ZoneId.systemDefault()): Map<LocalDate, List<PrayerLogEntry>> {
        val from = challenge.start.atStartOfDay(zone).toInstant().toEpochMilli()
        val until = challenge.end.plusDays(1).atStartOfDay(zone).toInstant().toEpochMilli()
        return log.filter { it.date in from until until && challenge.kind.counts(it.sessionId) && it.countsAsPrayerDay }
            .groupBy { it.day }
    }

    /** The days of the challenge with a prayer that counts for it */
    fun days(challenge: Challenge, log: List<PrayerLogEntry>): Set<LocalDate> = entriesByDay(challenge, log).keys

    /** When the challenge was completed: the first prayer of the day that reached the target */
    fun completion(challenge: Challenge, log: List<PrayerLogEntry>): Long? {
        val byDay = entriesByDay(challenge, log)
        if (byDay.size < challenge.target) return null
        val day = byDay.keys.sorted()[challenge.target - 1]
        return byDay[day]?.minOf { it.date }
    }
}
