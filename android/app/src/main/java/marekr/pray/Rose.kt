package marekr.pray

import kotlinx.serialization.Serializable
import java.time.DayOfWeek
import java.time.LocalDate
import java.time.YearMonth
import java.time.temporal.ChronoUnit
import java.time.temporal.TemporalAdjusters
import java.util.UUID

// MARK: - Mysteries of the Living Rosary

/**
 * One of the 20 rosary mysteries. In the Living Rosary (Róża Różańcowa) every member
 * prays the decade of one of them each day for a month.
 */
data class RoseMystery(val set: MysterySet, /** 1…5 within the set */ val number: Int) {
    val id: String get() = "${set.rawValue}.$number"

    /** Position in `all` (0…19) */
    val index: Int get() = all.indexOf(this).coerceAtLeast(0)

    companion object {
        /** All 20 in the usual order: joyful, luminous, sorrowful, glorious */
        val all: List<RoseMystery> = MysterySet.entries.flatMap { set -> (1..5).map { RoseMystery(set, it) } }

        /** The mystery at a position; counting goes on around the circle (20 → 1) */
        fun at(index: Int): RoseMystery = all[((index % all.size) + all.size) % all.size]

        /** From an identifier such as "sorrowful.3" */
        fun fromId(id: String): RoseMystery? {
            val parts = id.split(".")
            val set = parts.getOrNull(0)?.let { MysterySet.fromRaw(it) } ?: return null
            val number = parts.getOrNull(1)?.toIntOrNull()?.takeIf { it in 1..5 } ?: return null
            return if (parts.size == 2) RoseMystery(set, number) else null
        }
    }
}

// MARK: - When the mysteries change

/** The day each month on which every member moves on to the next mystery */
enum class RoseChangeDay(val rawValue: String) {
    FIRST_SUNDAY("firstSunday"),
    FIRST_SATURDAY("firstSaturday"),
    FIRST_DAY("firstDay");

    val titleKey: String get() = "ui_rose_change_$rawValue"

    /** The change day in the month of `date` */
    fun dateInMonthOf(date: LocalDate): LocalDate {
        val first = date.withDayOfMonth(1)
        return when (this) {
            FIRST_DAY -> first
            FIRST_SUNDAY -> first.with(TemporalAdjusters.nextOrSame(DayOfWeek.SUNDAY))
            FIRST_SATURDAY -> first.with(TemporalAdjusters.nextOrSame(DayOfWeek.SATURDAY))
        }
    }

    /** The change day on or before `date`: the start of the period `date` belongs to */
    fun periodStart(containing: LocalDate): LocalDate {
        val thisMonth = dateInMonthOf(containing)
        return if (!containing.isBefore(thisMonth)) thisMonth else dateInMonthOf(thisMonth.minusMonths(1))
    }

    /** The first change day after `date` */
    fun nextChange(after: LocalDate): LocalDate = dateInMonthOf(periodStart(after).plusMonths(1))

    companion object {
        fun fromRaw(raw: String?) = entries.firstOrNull { it.rawValue == raw }
    }
}

// MARK: - Membership

/**
 * Being a member of a rose: the mystery, the change day, the intention and – for the person
 * who leads the rose (zelator) – the list of members.
 *
 * The mystery is not stored for every month. The app remembers which mystery was prayed in one
 * period (`anchorMystery` from `anchor`) and counts on from there: each change day moves to the
 * next of the 20 mysteries. Dates are stored as epoch days.
 */
@Serializable
data class RoseMembership(
    /** Each rose has its own id – one person can belong to several roses */
    val id: String = UUID.randomUUID().toString(),
    val name: String = "",
    val anchorMystery: Int,
    /** Start of the period in which `anchorMystery` was prayed (a change day) */
    val anchor: Long,
    val changeDay: String = RoseChangeDay.FIRST_SUNDAY.rawValue,
    /** The common intention of the month */
    val intention: String = "",
    /** Our Father, three Hail Marys and Glory Be before the decade (not every rose prays them) */
    val includesIntroduction: Boolean = false,
    val joinedAt: Long,
    // Zelator: members in order; member i prays the mystery after member i - 1
    val roster: List<String> = emptyList(),
    val rosterFirstMystery: Int = 0,
    val rosterAnchor: Long? = null,
) {
    val change: RoseChangeDay get() = RoseChangeDay.fromRaw(changeDay) ?: RoseChangeDay.FIRST_SUNDAY

    /** Prayer identifier in the log and in saved progress, e.g. "rose.5F2A…" */
    val sessionId: String get() = "rose.$id"

    // MARK: Rotation

    /** The mystery prayed on a given day */
    fun mystery(date: LocalDate = LocalDate.now()): RoseMystery =
        RoseMystery.at(anchorMystery + months(LocalDate.ofEpochDay(anchor), change.periodStart(date)))

    fun periodStart(date: LocalDate = LocalDate.now()): LocalDate = change.periodStart(date)

    fun nextChange(date: LocalDate = LocalDate.now()): LocalDate = change.nextChange(date)

    /** Which month of the 20-month cycle this is since joining (1…20) */
    fun monthInCycle(date: LocalDate = LocalDate.now()): Int =
        months(change.periodStart(LocalDate.ofEpochDay(joinedAt)), change.periodStart(date)) % RoseMystery.all.size + 1

    /** Sets the mystery of the current period by hand; counting goes on from it */
    fun withMystery(mystery: RoseMystery, now: LocalDate = LocalDate.now()) =
        copy(anchorMystery = mystery.index, anchor = change.periodStart(now).toEpochDay())

    /** Changes the change day and keeps the mystery of the current period */
    fun withChangeDay(day: RoseChangeDay, now: LocalDate = LocalDate.now()): RoseMembership {
        val current = mystery(now)
        return copy(changeDay = day.rawValue).withMystery(current, now)
    }

    // MARK: Zelator

    /** The mystery of the member at a position in the list */
    fun rosterMystery(position: Int, date: LocalDate = LocalDate.now()): RoseMystery {
        val start = LocalDate.ofEpochDay(rosterAnchor ?: anchor)
        return RoseMystery.at(rosterFirstMystery + position + months(start, change.periodStart(date)))
    }

    /** Sets which mystery the first member prays in the current period */
    fun withRosterFirstMystery(mystery: RoseMystery, now: LocalDate = LocalDate.now()) =
        copy(rosterFirstMystery = mystery.index, rosterAnchor = change.periodStart(now).toEpochDay())

    companion object {
        const val LIST_KEY = "roses"

        /** Joins with the mystery prayed in the current period */
        fun join(mystery: RoseMystery, changeDay: RoseChangeDay, name: String, intention: String,
                 now: LocalDate = LocalDate.now()) = RoseMembership(
            name = name,
            intention = intention,
            changeDay = changeDay.rawValue,
            anchorMystery = mystery.index,
            anchor = changeDay.periodStart(now).toEpochDay(),
            joinedAt = now.toEpochDay(),
        )

        /** Periods are counted in calendar months, by the month in which each period starts */
        fun months(start: LocalDate, end: LocalDate): Int =
            ChronoUnit.MONTHS.between(YearMonth.from(start), YearMonth.from(end)).toInt()
    }
}

// MARK: - The daily decade

/**
 * The decade of the rose: sign of the cross, the intention, the mystery with its meditation,
 * optionally the introductory prayers, the decade with O My Jesus, and the sign of the cross.
 */
fun Sessions.rose(membership: RoseMembership, date: LocalDate = LocalDate.now()): PrayerSession {
    val mystery = membership.mystery(date)
    val decade = mystery.number
    val steps = mutableListOf<PrayerStep>()
    fun add(key: String, decade: Int? = null, beads: Pair<Int, Int>? = null, literal: String? = null) {
        steps += PrayerStep(steps.size, key, key + "_prayer", decade, beadTotal = beads?.first,
            beadFilled = beads?.second ?: 0, literalBody = literal)
    }

    add("sign_of_the_cross")
    val intention = membership.intention.trim()
    if (intention.isNotEmpty()) add("ui_rose_intention", literal = intention)

    steps += PrayerStep(steps.size, mystery.set.mysteryKey(decade), mystery.set.descriptionKey(decade), decade,
        isAnnouncement = true, beadTotal = 10, beadFilled = 0)
    if (membership.includesIntroduction) {
        add("holy_father", decade)
        for (i in 1..3) add("hail_mary", decade, 3 to i)
        add("glory_be", decade)
    }
    add("holy_father", decade, 10 to 0)
    for (i in 1..10) add("hail_mary", decade, 10 to i)
    add("glory_be", decade, 10 to 10)
    add("o_my_jesus", decade, 10 to 10)
    add("sign_of_the_cross")

    return PrayerSession(membership.sessionId, LanguageDomain.ROSARY, "text_rose", SessionInfo.ROSE_TINT, mystery.set, steps)
}

// MARK: - The rose counter

/** The counter of one rose, computed from the prayer log */
data class RoseSummary(
    val days: Set<LocalDate> = emptySet(),
    val total: Int = 0,
    val achievements: List<AchievementStatus> = emptyList(),
) {
    /** Days with the decade prayed in the period [start, end) */
    fun daysPrayed(start: LocalDate, end: LocalDate) = days.count { !it.isBefore(start) && it.isBefore(end) }

    fun streak(today: LocalDate = LocalDate.now()) = PrayerLog.streak(days, today)

    fun prayedToday(today: LocalDate = LocalDate.now()) = today in days

    companion object {
        /** Achievements of the Living Rosary – also shown for each rose separately */
        val ACHIEVEMENT_IDS = listOf("rose_month", "rose_cycle")

        fun of(log: List<PrayerLogEntry>, roseId: String): RoseSummary {
            val own = log.filter { SessionInfo.roseId(it.sessionId) == roseId }
            val statuses = Achievements.evaluate(own)
            return RoseSummary(own.map { it.day }.toSet(), own.size, ACHIEVEMENT_IDS.mapNotNull { statuses[it] })
        }

        /** Number of days in the period [start, end) */
        fun periodLength(start: LocalDate, end: LocalDate) = ChronoUnit.DAYS.between(start, end).toInt()
    }
}

// MARK: - Texts

/** "3. The Crowning with Thorns" – in the rosary language */
fun Localizer.roseMysteryTitle(mystery: RoseMystery) =
    "${mystery.number}. ${string(mystery.set.mysteryKey(mystery.number), LanguageDomain.ROSARY)}"

/** "Sorrowful Mysteries · 3. The Crowning with Thorns" */
fun Localizer.roseMysteryFullTitle(mystery: RoseMystery) =
    "${string(mystery.set.titleKey, LanguageDomain.ROSARY)} · ${roseMysteryTitle(mystery)}"

/** The name of a rose; unnamed roses are told apart by their position in the list */
fun Localizer.roseName(rose: RoseMembership, roses: List<RoseMembership>): String {
    if (rose.name.isNotEmpty()) return rose.name
    val index = roses.indexOfFirst { it.id == rose.id }
    return if (roses.size > 1 && index >= 0) "${title("text_rose")} ${index + 1}" else title("text_rose")
}

/** The list of members with their mysteries, for the zelator to send to the rose */
fun Localizer.roseRosterText(rose: RoseMembership, now: LocalDate = LocalDate.now()): String {
    val lines = mutableListOf<String>()
    lines += if (rose.name.isEmpty()) title("text_rose") else "${title("text_rose")} – ${rose.name}"
    lines += string("ui_rose_list_title").replace("%@", format(rose.periodStart(now), java.time.format.FormatStyle.LONG))
    lines += ""
    rose.roster.forEachIndexed { position, member ->
        val name = member.trim().ifEmpty { "${position + 1}." }
        lines += "${position + 1}. $name – ${roseMysteryFullTitle(rose.rosterMystery(position, now))}"
    }
    if (rose.intention.isNotEmpty()) {
        lines += ""
        lines += "${string("ui_rose_intention")}: ${rose.intention}"
    }
    lines += ""
    lines += "Pray"
    return lines.joinToString("\n")
}
