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
    val prayerDayTargets = listOf(10, 50, 100, 365)
    val rosaryTargets = listOf(10, 25, 50, 100, 250)
    val chapletTargets = listOf(10, 50)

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
            )

    val byId: Map<String, Achievement> = all.associateBy { it.id }

    private val prayerDayIds = prayerDayTargets.map { "days_$it" }
    private val streakIds = streakTargets.map { "streak_$it" }
    private val rosaryIds = rosaryTargets.map { "rosary_$it" }
    private val chapletIds = chapletTargets.map { "chaplet_$it" }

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
        class Run {
            var last: LocalDate? = null
            var length = 0
            fun add(day: LocalDate): Int {
                val last = last
                if (last == null) length = 1 else if (last != day) length = if (last.plusDays(1) == day) length + 1 else 1
                this.last = day
                return length
            }
        }

        var total = 0
        var rosaries = 0
        var chaplets = 0
        var pompeianParts = 0
        val sets = mutableSetOf<String>()
        val setsByDay = mutableMapOf<LocalDate, MutableSet<String>>()
        val octoberByYear = mutableMapOf<Int, Int>()
        val run = Run()
        val chapletRun = Run()
        val roseRun = Run()
        val roseMysteries = mutableSetOf<String>()
        val prayerDays = mutableSetOf<LocalDate>()
        val kindsByDay = mutableMapOf<LocalDate, MutableSet<String>>()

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
                    if (time.monthValue == 10) {
                        val count = (octoberByYear[time.year] ?: 0) + 1
                        octoberByYear[time.year] = count
                        bump("october", count, date)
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
                entry.sessionId.startsWith("pompeian.") -> {
                    // One novena day = three parts
                    pompeianParts++
                    bump("pompeian_27", pompeianParts / 3, date)
                    bump("pompeian_54", pompeianParts / 3, date)
                }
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
