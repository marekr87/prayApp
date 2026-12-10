package marekr.pray

import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

/** What a year of prayer looked like – worked out from the history and the intentions (as on iOS). */
data class YearSummary(
    val year: Int,
    /** 1…12 for the summary of one month, null for the whole year */
    val month: Int? = null,
    val prayers: Int = 0,
    /** Whole rosaries, also with additions */
    val rosaries: Int = 0,
    val chaplets: Int = 0,
    val pompeianParts: Int = 0,
    val roseDecades: Int = 0,
    val prayerDays: Int = 0,
    val longestStreak: Int = 0,
    /** The part of the rosary prayed most often (rosaries and novena parts) */
    val topMysteries: MysterySet? = null,
    /** When the user prayed most often (prayers added afterwards without a time are left out) */
    val timeOfDay: TimeOfDay? = null,
    /** 1…12 – the month with the most prayers */
    val busiestMonth: Int? = null,
    val answeredIntentions: Int = 0,
) {
    val isEmpty: Boolean get() = prayers == 0

    enum class TimeOfDay {
        MORNING, AFTERNOON, EVENING, NIGHT;

        val titleKey: String get() = "ui_time_" + name.lowercase()

        companion object {
            /** Morning 5–12, afternoon 12–18, evening 18–22, night 22–5 */
            fun of(hour: Int): TimeOfDay = when (hour) {
                in 5..11 -> MORNING
                in 12..17 -> AFTERNOON
                in 18..21 -> EVENING
                else -> NIGHT
            }
        }
    }

    companion object {
        private fun time(millis: Long, zone: ZoneId) = Instant.ofEpochMilli(millis).atZone(zone)

        fun make(year: Int, log: List<PrayerLogEntry>, intentions: List<PrayerIntention>,
                 zone: ZoneId = ZoneId.systemDefault(), month: Int? = null): YearSummary {
            fun inPeriod(millis: Long): Boolean {
                val at = time(millis, zone)
                return at.year == year && (month == null || at.monthValue == month)
            }
            val entries = log.filter { inPeriod(it.date) }
            var rosaries = 0; var chaplets = 0; var pompeian = 0; var rose = 0
            val sets = mutableMapOf<MysterySet, Int>()
            val times = mutableMapOf<TimeOfDay, Int>()
            val months = mutableMapOf<Int, Int>()
            for (entry in entries) {
                val id = entry.sessionId
                when {
                    SessionInfo.isRosary(id) -> rosaries++
                    id == "chaplet" -> chaplets++
                    id.startsWith("pompeian.") -> pompeian++
                    SessionInfo.isRose(id) -> rose++
                }
                SessionInfo.mysterySet(id)?.let { sets.merge(it, 1, Int::plus) }
                val at = time(entry.date, zone)
                if (entry.timeUnknown != true) times.merge(TimeOfDay.of(at.hour), 1, Int::plus)
                months.merge(at.monthValue, 1, Int::plus)
            }
            val days = entries.filter { countsAsPrayerDay(it, zone) }.map { time(it.date, zone).toLocalDate() }.toSet()
            return YearSummary(
                year = year,
                month = month,
                prayers = entries.size,
                rosaries = rosaries, chaplets = chaplets, pompeianParts = pompeian, roseDecades = rose,
                prayerDays = days.size,
                longestStreak = longestRun(days),
                // Ties go to the earlier one, so the result does not change between runs
                topMysteries = MysterySet.entries.filter { it in sets }.maxByOrNull { sets.getValue(it) },
                timeOfDay = TimeOfDay.entries.filter { it in times }.maxByOrNull { times.getValue(it) },
                // Within one month there is no busiest month to show
                busiestMonth = if (month != null) null else months.keys.sorted().maxByOrNull { months.getValue(it) },
                answeredIntentions = intentions.count { i -> i.answered?.let(::inPeriod) ?: false },
            )
        }

        /** A prayer started and finished on the same day */
        private fun countsAsPrayerDay(entry: PrayerLogEntry, zone: ZoneId): Boolean =
            entry.startedAt == null || time(entry.startedAt, zone).toLocalDate() == time(entry.date, zone).toLocalDate()

        /** The most days in a row */
        fun longestRun(days: Set<LocalDate>): Int {
            var longest = 0
            var current = 0
            var previous: LocalDate? = null
            for (day in days.sorted()) {
                current = if (previous?.plusDays(1) == day) current + 1 else 1
                longest = maxOf(longest, current)
                previous = day
            }
            return longest
        }

        /** The years that have prayers, newest first */
        fun years(log: List<PrayerLogEntry>, zone: ZoneId = ZoneId.systemDefault()): List<Int> =
            log.map { time(it.date, zone).year }.toSet().sortedDescending()

        /** From December to mid-January the home screen invites to look back at the year */
        fun isSeason(date: LocalDate = LocalDate.now()): Boolean =
            date.monthValue == 12 || (date.monthValue == 1 && date.dayOfMonth <= 15)

        /** In the first week of a month the home screen invites to look back at the month before */
        fun isMonthSeason(date: LocalDate = LocalDate.now()): Boolean = date.dayOfMonth <= 7 && !isSeason(date)

        /** The month before (year and month) */
        fun previousMonth(date: LocalDate = LocalDate.now()): Pair<Int, Int> =
            date.minusMonths(1).let { it.year to it.monthValue }

        /** The year shown in that season: the ending one in December, the past one in January */
        fun seasonYear(date: LocalDate = LocalDate.now()): Int = if (date.monthValue == 1) date.year - 1 else date.year
    }
}
