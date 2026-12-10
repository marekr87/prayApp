package marekr.pray

import androidx.compose.ui.graphics.Color
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

// MARK: - Achievement definition

data class Achievement(
    val id: String,
    /** Icon name – mapped to a Material icon in the UI */
    val icon: String,
    val tint: Color,
    val titleKey: String,
    /** Description; "%d" is replaced with the target value */
    val descKey: String,
    val target: Int,
    /** Show the number on the badge (tiered achievements) */
    val showsTarget: Boolean = false,
)

data class AchievementStatus(
    val achievement: Achievement,
    /** Progress 0…target */
    val value: Int,
    /** Epoch milliseconds */
    val unlockedAt: Long?,
) {
    val isUnlocked: Boolean get() = unlockedAt != null
    val fraction: Float get() = value.toFloat() / maxOf(achievement.target, 1)
}

// MARK: - List and evaluation (everything is derived from the prayer log)

object Achievements {
    private val gold = Color(0.95f, 0.74f, 0.30f)
    private val violet = Color(0.55f, 0.45f, 0.95f)
    private val rose = Color(0.88f, 0.45f, 0.64f)
    private val flame = Color(0.96f, 0.52f, 0.25f)
    private val sky = Color(0.35f, 0.65f, 0.95f)
    private val night = Color(0.32f, 0.36f, 0.78f)
    private val mint = Color(0.30f, 0.75f, 0.62f)

    /** Streak thresholds (prayer days in a row) */
    val streakTargets = listOf(3, 7, 14, 30, 50, 100, 365)
    /** Thresholds for the total number of prayer days */
    val prayerDayTargets = listOf(10, 50, 100, 200, 365, 500, 1000)
    val rosaryTargets = listOf(10, 25, 50, 100, 250, 500, 1000)
    val chapletTargets = listOf(10, 50, 100)
    val angelusTargets = listOf(30, 100)
    val intentionTargets = listOf(10, 50)
    val litanyTargets = listOf(10, 50)

    /** Tiered achievements: one per threshold, id in the form "prefix_threshold" */
    private fun tiered(prefix: String, targets: List<Int>, icon: String, tint: Color, titleKey: String, descKey: String) =
        targets.map { Achievement("${prefix}_$it", icon, tint, titleKey, descKey, it, showsTarget = true) }

    val all: List<Achievement> =
        listOf(Achievement("first", "sparkles", gold, "ach_first", "ach_first_desc", 1)) +
            tiered("rosary", rosaryTargets, "rosary", violet, "ach_rosary", "ach_rosary_desc") +
            listOf(
                Achievement("all_mysteries", "grid", sky, "ach_all_mysteries", "ach_all_mysteries_desc", 4),
                Achievement("full_day", "sun", gold, "ach_full_day", "ach_full_day_desc", 4),
                Achievement("october", "leaf", flame, "ach_october", "ach_october_desc", 10),
                Achievement("chaplet_first", "drop", SessionInfo.CHAPLET_TINT, "ach_chaplet_first", "ach_chaplet_first_desc", 1),
                Achievement("chaplet_hour", "clock", SessionInfo.CHAPLET_TINT, "ach_chaplet_hour", "ach_chaplet_hour_desc", 1),
                Achievement("chaplet_novena", "nine", SessionInfo.CHAPLET_TINT, "ach_chaplet_novena", "ach_chaplet_novena_desc", 9),
            ) +
            tiered("chaplet", chapletTargets, "drop_circle", SessionInfo.CHAPLET_TINT, "ach_chaplets", "ach_chaplets_desc") +
            tiered("streak", streakTargets, "flame", flame, "ach_streak", "ach_streak_desc") +
            tiered("days", prayerDayTargets, "calendar_check", mint, "ach_days", "ach_days_desc") +
            listOf(
                Achievement("pompeian_27", "hands", rose, "ach_pompeian_27", "ach_pompeian_27_desc", 27),
                Achievement("pompeian_54", "rosette", rose, "ach_pompeian_54", "ach_pompeian_54_desc", 54),
                Achievement("rose_month", "flower", SessionInfo.ROSE_TINT, "ach_rose_month", "ach_rose_month_desc", 30),
                Achievement("rose_cycle", "cycle", SessionInfo.ROSE_TINT, "ach_rose_cycle", "ach_rose_cycle_desc", 20),
                Achievement("morning", "sunrise", sky, "ach_morning", "ach_morning_desc", 1),
                Achievement("evening", "moon", night, "ach_evening", "ach_evening_desc", 1),
                Achievement("trio", "stack", gold, "ach_trio", "ach_trio_desc", 3),
                Achievement("night_watch", "moon", night, "ach_night_watch", "ach_night_watch_desc", 1),
                Achievement("angelus_first", "bell", gold, "ach_angelus_first", "ach_angelus_first_desc", 1),
                Achievement("angelus_noon", "sun", gold, "ach_angelus_noon", "ach_angelus_noon_desc", 1),
            ) +
            tiered("angelus", angelusTargets, "bell_badge", gold, "ach_angelus", "ach_angelus_desc") +
            listOf(
                Achievement("may", "flower_may", sky, "ach_may", "ach_may_desc", 10),
                Achievement("first_saturdays", "five", sky, "ach_first_saturdays", "ach_first_saturdays_desc", 5),
                Achievement("first_fridays", "heart", rose, "ach_first_fridays", "ach_first_fridays_desc", 9),
                Achievement("christmas", "star", gold, "ach_christmas", "ach_christmas_desc", 1),
                Achievement("easter", "sunrise", gold, "ach_easter", "ach_easter_desc", 1),
                Achievement("intention_first", "intention", mint, "ach_intention_first", "ach_intention_first_desc", 1),
            ) +
            tiered("intentions", intentionTargets, "intention", mint, "ach_intentions", "ach_intentions_desc") +
            listOf(Achievement("litany_first", "litany", Litany.TINT, "ach_litany_first", "ach_litany_first_desc", 1)) +
            tiered("litanies", litanyTargets, "litany", Litany.TINT, "ach_litanies", "ach_litanies_desc") +
            listOf(
                Achievement("viacrucis_first", "cross", WayOfTheCross.TINT, "ach_viacrucis_first", "ach_viacrucis_first_desc", 1),
                Achievement("good_friday", "hourglass", WayOfTheCross.TINT, "ach_good_friday", "ach_good_friday_desc", 1),
            ) +
            // The seasonal challenges: completed in any year
            Challenge.Kind.entries.map {
                Achievement(it.achievementId, "challenge_${it.rawValue}", it.tint, it.titleKey, "ach_challenge_desc", 1)
            }

    val byId: Map<String, Achievement> = all.associateBy { it.id }

    private val prayerDayIds = prayerDayTargets.map { "days_$it" }
    private val streakIds = streakTargets.map { "streak_$it" }
    private val rosaryIds = rosaryTargets.map { "rosary_$it" }
    private val chapletIds = chapletTargets.map { "chaplet_$it" }
    private val angelusIds = angelusTargets.map { "angelus_$it" }
    private val intentionIds = intentionTargets.map { "intentions_$it" }
    private val litanyIds = litanyTargets.map { "litanies_$it" }

    /**
     * The achievements of version 1.4, when cards came with the collection. Every achievement
     * brings bonus cards, and the cards are drawn again from the whole log on every change – so an
     * achievement added later and counted backwards would shuffle the cards already collected.
     * The later ones therefore bring cards only when earned after `LATER_CARDS_SINCE`.
     */
    val originalIds: Set<String> = (listOf("first", "all_mysteries", "full_day", "october",
        "chaplet_first", "chaplet_hour", "chaplet_novena", "pompeian_27", "pompeian_54",
        "rose_month", "rose_cycle", "morning", "evening", "trio") +
        listOf(3, 7, 14, 30, 50, 100, 365).map { "streak_$it" } +
        listOf(10, 50, 100, 365).map { "days_$it" } +
        listOf(10, 25, 50, 100, 250).map { "rosary_$it" } +
        listOf(10, 50).map { "chaplet_$it" }).toSet()
    /** When the achievements added in version 1.5 start bringing cards (1 February 2027, UTC) */
    const val LATER_CARDS_SINCE = 1_801_440_000_000L

    /** Whether the achievement brings bonus cards to the collection */
    fun bringsCards(status: AchievementStatus): Boolean {
        val date = status.unlockedAt ?: return false
        return status.achievement.id in originalIds || date >= LATER_CARDS_SINCE
    }

    /** Walks the log chronologically and records when each achievement was unlocked */
    fun evaluate(log: List<PrayerLogEntry>, zone: ZoneId = ZoneId.systemDefault()): Map<String, AchievementStatus> {
        val values = mutableMapOf<String, Int>()
        val dates = mutableMapOf<String, Long>()

        fun bump(id: String, value: Int, at: Long) {
            values[id] = maxOf(values[id] ?: 0, value)
            val achievement = byId[id]
            if (id !in dates && achievement != null && value >= achievement.target) dates[id] = at
        }

        /** Days in a row: continues when the day follows the last one, starts again otherwise */
        class Run(val grace: Boolean = false) {
            var last: LocalDate? = null
            var length = 0
            val graceMonths = mutableSetOf<Int>()
            fun add(day: LocalDate): Int {
                val last = last
                if (last == null) {
                    length = 1
                } else if (last != day) {
                    val missed = last.plusDays(1)
                    when {
                        missed == day -> length++
                        // One missed day a month is protected (StreakGrace)
                        grace && missed.plusDays(1) == day && StreakGrace.canBridge(missed, graceMonths) -> {
                            length += 2
                            graceMonths += StreakGrace.monthKey(missed)
                        }
                        else -> {
                            length = 1
                            graceMonths.clear()
                        }
                    }
                }
                this.last = day
                return length
            }
        }

        /** Months in a row: the same month keeps the run, the next one extends it, a gap starts again */
        class MonthRun {
            var last: Int? = null
            var run = 0
            fun add(month: Int): Int {
                if (last == month) return run
                run = if (last == month - 1) run + 1 else 1
                last = month
                return run
            }
        }

        var total = 0
        var rosaries = 0
        var chaplets = 0
        var pompeianParts = 0
        val sets = mutableSetOf<String>()
        val setsByDay = mutableMapOf<LocalDate, MutableSet<String>>()
        val octoberByYear = mutableMapOf<Int, Int>()
        val run = Run(grace = true)
        val chapletRun = Run()
        val roseRun = Run()
        val roseMysteries = mutableSetOf<String>()
        val prayerDays = mutableSetOf<LocalDate>()
        val kindsByDay = mutableMapOf<LocalDate, MutableSet<String>>()
        var angeluses = 0
        var intentions = 0
        var litanies = 0
        val mayByYear = mutableMapOf<Int, Int>()
        val easterByYear = mutableMapOf<Int, LocalDate>()
        val firstSaturdays = MonthRun()
        val firstFridays = MonthRun()

        for (entry in log.sortedBy { it.date }) {
            val date = entry.date
            val time = Instant.ofEpochMilli(date).atZone(zone)
            val day = time.toLocalDate()
            val hour = time.hour

            total++
            bump("first", total, date)

            // Prayer day: a prayer started and finished on the same day
            if (entry.countsAsPrayerDay) {
                prayerDays += day
                prayerDayIds.forEach { bump(it, prayerDays.size, date) }
                val length = run.add(day)
                streakIds.forEach { bump(it, length, date) }
            }

            if (hour < 7) bump("morning", 1, date)
            if (hour >= 21) bump("evening", 1, date)
            // Prayers added afterwards are stored at midday – their hour is not known
            val knownHour = if (entry.timeUnknown == true) null else hour
            if (knownHour != null && knownHour < 4) bump("night_watch", 1, date)

            // Feasts
            val month = time.monthValue
            if (month == 12 && time.dayOfMonth == 25) bump("christmas", 1, date)
            val easter = easterByYear.getOrPut(time.year) { Liturgy.easter(time.year) }
            if (day == easter) bump("easter", 1, date)
            if (entry.sessionId == WayOfTheCross.SESSION_ID) {
                bump("viacrucis_first", 1, date)
                // Good Friday: two days before Easter
                if (day == easter.minusDays(2)) bump("good_friday", 1, date)
            }
            // The first Friday of the month (any prayer), nine months in a row
            if (time.dayOfWeek == java.time.DayOfWeek.FRIDAY && time.dayOfMonth <= 7) {
                bump("first_fridays", firstFridays.add(time.year * 12 + month), date)
            }
            if (entry.intentionId != null) {
                intentions++
                bump("intention_first", intentions, date)
                intentionIds.forEach { bump(it, intentions, date) }
            }

            // Rosary, chaplet and novena on the same day; the rosary with additions is a rosary as well
            val kind = if (SessionInfo.isRosary(entry.sessionId)) "rosary" else entry.sessionId.substringBefore(".")
            val kinds = kindsByDay.getOrPut(day) { mutableSetOf() }.apply { add(kind) }
            bump("trio", kinds.size, date)

            val set = SessionInfo.mysterySet(entry.sessionId)
            when {
                SessionInfo.isRosary(entry.sessionId) && set != null -> {
                    rosaries++
                    rosaryIds.forEach { bump(it, rosaries, date) }
                    sets += set.rawValue
                    bump("all_mysteries", sets.size, date)
                    val daySets = setsByDay.getOrPut(day) { mutableSetOf() }.apply { add(set.rawValue) }
                    bump("full_day", daySets.size, date)
                    if (month == 10) {
                        val count = (octoberByYear[time.year] ?: 0) + 1
                        octoberByYear[time.year] = count
                        bump("october", count, date)
                    } else if (month == 5) {
                        val count = (mayByYear[time.year] ?: 0) + 1
                        mayByYear[time.year] = count
                        bump("may", count, date)
                    }
                    // The first Saturday of the month, five months in a row
                    if (time.dayOfWeek == java.time.DayOfWeek.SATURDAY && time.dayOfMonth <= 7) {
                        bump("first_saturdays", firstSaturdays.add(time.year * 12 + month), date)
                    }
                }
                entry.sessionId == "chaplet" -> {
                    chaplets++
                    bump("chaplet_first", chaplets, date)
                    chapletIds.forEach { bump(it, chaplets, date) }
                    if (hour == 15) bump("chaplet_hour", 1, date)
                    bump("chaplet_novena", chapletRun.add(day), date)
                }
                SessionInfo.isRose(entry.sessionId) -> {
                    // The decade of the Living Rosary: days in a row and the different mysteries
                    bump("rose_month", roseRun.add(day), date)
                    entry.roseMystery?.let { roseMysteries += it }
                    bump("rose_cycle", roseMysteries.size, date)
                }
                entry.sessionId == "angelus" || entry.sessionId == "regina" -> {
                    angeluses++
                    bump("angelus_first", angeluses, date)
                    angelusIds.forEach { bump(it, angeluses, date) }
                    if (knownHour == 12) bump("angelus_noon", 1, date)
                }
                entry.sessionId.startsWith(Litany.ID_PREFIX) -> {
                    litanies++
                    bump("litany_first", litanies, date)
                    litanyIds.forEach { bump(it, litanies, date) }
                }
                entry.sessionId.startsWith("pompeian.") -> {
                    // One novena day = three parts
                    pompeianParts++
                    bump("pompeian_27", pompeianParts / 3, date)
                    bump("pompeian_54", pompeianParts / 3, date)
                }
            }
        }

        // The seasonal challenges, in every year of the log
        if (log.isNotEmpty()) {
            val years = log.minOf { it.day.year }..log.maxOf { it.day.year }
            for (kind in Challenge.Kind.entries) for (year in years) {
                Challenges.completion(Challenges.challenge(kind, year), log)?.let { bump(kind.achievementId, 1, it) }
            }
        }

        return all.associate { achievement ->
            achievement.id to AchievementStatus(
                achievement,
                minOf(values[achievement.id] ?: 0, achievement.target),
                dates[achievement.id],
            )
        }
    }
}

fun Localizer.achievementTitle(achievement: Achievement) = string(achievement.titleKey)

fun Localizer.achievementDescription(achievement: Achievement) =
    string(achievement.descKey).replace("%d", achievement.target.toString())
