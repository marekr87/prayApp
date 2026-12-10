package marekr.pray

import androidx.compose.ui.graphics.Color
import java.time.DayOfWeek
import java.time.LocalDate

// MARK: - Rosary parts

enum class MysterySet(val tint: Color) {
    // The spelling "joyfull" matches the keys in prayers.json
    JOYFULL(Color(0.30f, 0.62f, 0.95f)),
    LUMINOUS(Color(0.95f, 0.74f, 0.30f)),
    SORROWFUL(Color(0.80f, 0.25f, 0.35f)),
    GLORIOUS(Color(0.62f, 0.45f, 0.92f));

    val rawValue: String get() = name.lowercase()

    /** Title key, e.g. "Joyful Mysteries" */
    val titleKey: String get() = "${rawValue}_mysteries_title"

    fun mysteryKey(number: Int) = "${rawValue}_mystery_$number"
    fun descriptionKey(number: Int) = "${rawValue}_mystery_${number}_description"
    fun fruitKey(number: Int) = "${rawValue}_mystery_${number}_fruit"

    /** Weekday indexes (0 = Monday … 6 = Sunday) – matching the days_of_the_week list */
    val weekdayIndexes: List<Int>
        get() = when (this) {
            JOYFULL -> listOf(0, 5)
            SORROWFUL -> listOf(1, 4)
            GLORIOUS -> listOf(2, 6)
            LUMINOUS -> listOf(3)
        }

    companion object {
        fun fromRaw(raw: String): MysterySet? = entries.firstOrNull { it.rawValue == raw }

        /** The suggested part for a given day */
        fun forDay(date: LocalDate = LocalDate.now()): MysterySet = when (date.dayOfWeek) {
            DayOfWeek.MONDAY, DayOfWeek.SATURDAY -> JOYFULL
            DayOfWeek.TUESDAY, DayOfWeek.FRIDAY -> SORROWFUL
            DayOfWeek.WEDNESDAY, DayOfWeek.SUNDAY -> GLORIOUS
            else -> LUMINOUS
        }

        /** Pompeian novena: three parts every day */
        val pompeianParts = listOf(JOYFULL, SORROWFUL, GLORIOUS)
    }
}

// MARK: - Prayer step

data class PrayerStep(
    val id: Int,
    /** Title key in Localizer */
    val titleKey: String,
    /** Body key in Localizer */
    val bodyKey: String,
    /** Decade number (1…5) if the step belongs to one */
    val decade: Int? = null,
    /** Mystery announcement (title + meditation) */
    val isAnnouncement: Boolean = false,
    /** Beads: how many in total and how many already prayed */
    val beadTotal: Int? = null,
    val beadFilled: Int = 0,
    /** Optional prayer (e.g. at the end of the chaplet) */
    val isOptional: Boolean = false,
    /** Text written by the user (the intention of the rose) instead of a text from the prayer files */
    val literalBody: String? = null,
    /** Rosary with additions: which addition belongs to this Hail Mary (e.g. "joyfull_1.3") */
    val additionKey: String? = null,
)

data class PrayerSession(
    val id: String,
    /** Which language to show the prayer texts in */
    val domain: LanguageDomain,
    val titleKey: String,
    val tint: Color,
    val mysterySet: MysterySet?,
    val steps: List<PrayerStep>,
    /** Rosary with additions: ready or own additions (null for other prayers) */
    val additionsMode: RosaryAdditions.Mode? = null,
    /** Rosary with additions: full or short form */
    val additionsForm: RosaryAdditions.Form? = null,
) {
    /** Steps grouped: beginning, each decade, conclusion */
    val sections: List<StepSection> by lazy {
        val result = mutableListOf<StepSection>()
        var seenDecade = false
        for (step in steps) {
            val kind = when {
                step.decade != null -> StepSection.Kind.Decade(step.decade).also { seenDecade = true }
                seenDecade -> StepSection.Kind.Ending
                else -> StepSection.Kind.Intro
            }
            if (result.lastOrNull()?.kind == kind) {
                result[result.lastIndex] = result.last().copy(steps = result.last().steps + step)
            } else {
                result += StepSection(kind, listOf(step))
            }
        }
        result
    }

    /**
     * Bead counter shown in the list (e.g. “3/10”), only for consecutive repetitions of the same prayer.
     * Skips steps that merely inherit the full bead state (e.g. “Glory Be” after a decade).
     */
    fun beadLabel(step: PrayerStep): String? {
        val total = step.beadTotal ?: return null
        if (step.beadFilled <= 0 || step.isAnnouncement) return null
        val previous = steps.getOrNull(step.id - 1)
        val isCounting = step.beadFilled == 1 || previous?.beadFilled == step.beadFilled - 1
        return if (isCounting) "${step.beadFilled}/$total" else null
    }
}

// MARK: - Step sections (the “Go to step” list)

data class StepSection(val kind: Kind, val steps: List<PrayerStep>) {
    sealed interface Kind {
        data object Intro : Kind
        data class Decade(val number: Int) : Kind
        data object Ending : Kind
    }
}

// MARK: - Building sessions

object Sessions {

    private class Builder {
        val steps = mutableListOf<PrayerStep>()

        fun prayer(key: String, decade: Int? = null, beads: Pair<Int, Int>? = null, optional: Boolean = false) {
            steps += PrayerStep(
                id = steps.size,
                titleKey = key,
                bodyKey = key + "_prayer",
                decade = decade,
                beadTotal = beads?.first,
                beadFilled = beads?.second ?: 0,
                isOptional = optional,
            )
        }

        fun announcement(set: MysterySet, decade: Int) {
            steps += PrayerStep(
                id = steps.size,
                titleKey = set.mysteryKey(decade),
                bodyKey = set.descriptionKey(decade),
                decade = decade,
                isAnnouncement = true,
                beadTotal = 10,
                beadFilled = 0,
            )
        }
    }

    fun rosary(
        set: MysterySet,
        id: String = "rosary.${set.rawValue}",
        titleKey: String = "text_rosary",
        domain: LanguageDomain = LanguageDomain.ROSARY,
    ): PrayerSession {
        val b = Builder()

        b.prayer("sign_of_the_cross")
        b.prayer("credo")
        b.prayer("holy_father")
        for (i in 1..3) b.prayer("hail_mary", beads = 3 to i)
        b.prayer("glory_be")
        b.prayer("o_my_jesus")

        for (d in 1..5) {
            b.announcement(set, d)
            b.prayer("holy_father", decade = d, beads = 10 to 0)
            for (i in 1..10) b.prayer("hail_mary", decade = d, beads = 10 to i)
            b.prayer("glory_be", decade = d, beads = 10 to 10)
            b.prayer("o_my_jesus", decade = d, beads = 10 to 10)
        }

        b.prayer("holy_queen")
        b.prayer("closing_prayer")
        b.prayer("sign_of_the_cross")

        return PrayerSession(id, domain, titleKey, set.tint, set, b.steps)
    }

    fun pompeianPart(set: MysterySet): PrayerSession =
        rosary(set, id = "pompeian.${set.rawValue}", titleKey = "text_pompeian", domain = LanguageDomain.POMPEIAN)

    /**
     * The chaplet; skips optional prayers that the source for the chosen language does not include
     * (e.g. in Turkish).
     */
    fun chaplet(language: AppLanguage, loc: Localizer): PrayerSession {
        val b = Builder()

        // Beginning: Sign of the Cross, Our Father, Hail Mary, the Creed
        b.prayer("sign_of_the_cross")
        b.prayer("holy_father")
        b.prayer("hail_mary")
        b.prayer("credo")

        // 5 decades: Eternal Father + 10 × For the sake of His sorrowful Passion
        for (d in 1..5) {
            b.prayer("chaplet_eternal_father", decade = d, beads = 10 to 0)
            for (i in 1..10) b.prayer("chaplet_passion", decade = d, beads = 10 to i)
        }

        // At the end 3 × Holy God
        for (i in 1..3) b.prayer("chaplet_holy_god", beads = 3 to i)

        // Optional prayers
        b.prayer("chaplet_blood_water", optional = true)
        b.prayer("chaplet_trust", optional = true)

        val steps = b.steps
            .filter { !it.isOptional || loc.hasExtra(it.bodyKey, language.code) }
            // Renumber the steps so that id matches the position
            .mapIndexed { index, step -> step.copy(id = index) }
        return PrayerSession("chaplet", LanguageDomain.CHAPLET, "text_chaplet", SessionInfo.CHAPLET_TINT, null, steps)
    }
}

// MARK: - Prayer information by identifier

object SessionInfo {
    val CHAPLET_TINT = Color(0.86f, 0.27f, 0.30f)
    val ROSARY_TINT = Color(0.42f, 0.45f, 0.95f)
    val POMPEIAN_TINT = Color(0.88f, 0.45f, 0.64f)
    val ROSE_TINT = Color(0.90f, 0.40f, 0.55f)
    const val ADDITIONS_PREFIX = "additions."

    /** All prayers that can be started and paused (the roses come from the memberships) */
    val allIds: List<String> = MysterySet.entries.map { "rosary.${it.rawValue}" } +
        MysterySet.entries.map { "$ADDITIONS_PREFIX${it.rawValue}" } + "chaplet" +
        MysterySet.pompeianParts.map { "pompeian.${it.rawValue}" }

    /** A whole rosary – also the rosary with additions (both count as rosaries) */
    fun isRosary(id: String) = id.startsWith("rosary.") || id.startsWith(ADDITIONS_PREFIX)

    fun isRose(id: String) = id == "rose" || id.startsWith("rose.")

    /** The decade of a rose: "rose.<id>" */
    fun roseId(id: String): String? = if (id.startsWith("rose.")) id.removePrefix("rose.") else null

    fun mysterySet(id: String): MysterySet? {
        if (isRose(id)) return null
        return id.split(".").getOrNull(1)?.let { MysterySet.fromRaw(it) }
    }

    fun titleKey(id: String): String = when {
        id == "angelus" -> "ui_angelus_reminder"
        id == "regina" -> "text_regina_caeli"
        id == WayOfTheCross.SESSION_ID -> WayOfTheCross.TITLE_KEY
        Litany.fromSessionId(id) != null -> Litany.fromSessionId(id)!!.titleKey
        id.startsWith("chaplet") -> "text_chaplet"
        id.startsWith("pompeian") -> "text_pompeian"
        isRose(id) -> "text_rose"
        id.startsWith(ADDITIONS_PREFIX) -> "text_rosary_additions"
        else -> "text_rosary"
    }

    fun tint(id: String): Color = when {
        id == "angelus" || id == "regina" -> ANGELUS_TINT
        id == WayOfTheCross.SESSION_ID -> WayOfTheCross.TINT
        id.startsWith(Litany.ID_PREFIX) -> Litany.TINT
        isRose(id) -> ROSE_TINT
        else -> mysterySet(id)?.tint ?: CHAPLET_TINT
    }
}
