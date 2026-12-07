package marekr.pray

import androidx.compose.ui.graphics.Color
import java.time.DayOfWeek
import java.time.LocalDate

/** Dates of the liturgical year, worked out on the device (no network) – the same as Liturgy.swift */
object Liturgy {
    /** Easter Sunday in the Gregorian calendar (the "anonymous Gregorian" computus) */
    fun easter(year: Int): LocalDate {
        val a = year % 19
        val b = year / 100
        val c = year % 100
        val d = b / 4
        val e = b % 4
        val f = (b + 8) / 25
        val g = (b - f + 1) / 3
        val h = (19 * a + b - d - g + 15) % 30
        val i = c / 4
        val k = c % 4
        val l = (32 + 2 * e + 2 * i - h - k) % 7
        val m = (a + 11 * h + 22 * l) / 451
        val month = (h + l - 7 * m + 114) / 31
        val day = (h + l - 7 * m + 114) % 31 + 1
        return LocalDate.of(year, month, day)
    }

    fun pentecost(year: Int): LocalDate = easter(year).plusDays(49)

    /** From Easter Sunday to Pentecost – the Regina Caeli is prayed instead of the Angelus */
    fun isEasterSeason(date: LocalDate): Boolean = !date.isBefore(easter(date.year)) && !date.isAfter(pentecost(date.year))

    /** The fourth Sunday before Christmas (between 27 November and 3 December) */
    fun firstSundayOfAdvent(year: Int): LocalDate {
        val christmas = LocalDate.of(year, 12, 25)
        val back = if (christmas.dayOfWeek == DayOfWeek.SUNDAY) 7 else christmas.dayOfWeek.value % 7
        return christmas.minusDays((back + 21).toLong())
    }

    /** The Sunday after 6 January – it closes the Christmas season */
    fun baptismOfTheLord(year: Int): LocalDate {
        val epiphany = LocalDate.of(year, 1, 6)
        return epiphany.plusDays((7 - epiphany.dayOfWeek.value % 7).toLong())
    }

    enum class Season(val color: Color) {
        ADVENT(Color(0.48f, 0.30f, 0.66f)), CHRISTMAS(Color(0.93f, 0.78f, 0.36f)), LENT(Color(0.48f, 0.30f, 0.66f)),
        TRIDUUM(Color(0.78f, 0.18f, 0.22f)), EASTER(Color(0.93f, 0.78f, 0.36f)), ORDINARY(Color(0.30f, 0.62f, 0.38f));

        val titleKey: String get() = "lit_season_" + name.lowercase()
    }

    fun season(date: LocalDate): Season {
        val year = date.year
        val easter = easter(year)
        val ash = easter.minusDays(46)
        val holyThursday = easter.minusDays(3)
        return when {
            !date.isAfter(baptismOfTheLord(year)) || !date.isBefore(LocalDate.of(year, 12, 25)) -> Season.CHRISTMAS
            !date.isBefore(firstSundayOfAdvent(year)) -> Season.ADVENT
            !date.isBefore(ash) && date.isBefore(holyThursday) -> Season.LENT
            !date.isBefore(holyThursday) && date.isBefore(easter) -> Season.TRIDUUM
            !date.isBefore(easter) && !date.isAfter(pentecost(year)) -> Season.EASTER
            else -> Season.ORDINARY
        }
    }

    /**
     * Solemnities and feasts of the whole Church (no memorials of saints – they differ by country),
     * and the solemnities of the country of the app language (for now Poland, from the calendar
     * of the Polish Bishops' Conference) – the same as Liturgy.swift
     */
    enum class Feast(val key: String) {
        MARY_MOTHER_OF_GOD("maryMotherOfGod"), EPIPHANY("epiphany"), BAPTISM_OF_THE_LORD("baptismOfTheLord"),
        PRESENTATION("presentation"), ST_JOSEPH("stJoseph"), ANNUNCIATION("annunciation"), ASH_WEDNESDAY("ashWednesday"),
        PALM_SUNDAY("palmSunday"), HOLY_THURSDAY("holyThursday"), GOOD_FRIDAY("goodFriday"), HOLY_SATURDAY("holySaturday"),
        EASTER("easter"), EASTER_MONDAY("easterMonday"), DIVINE_MERCY("divineMercy"),
        ST_ADALBERT("stAdalbert"), OUR_LADY_QUEEN_OF_POLAND("ourLadyQueenOfPoland"), ST_STANISLAUS("stStanislaus"),
        ASCENSION("ascension"), PENTECOST("pentecost"), TRINITY("trinity"),
        CORPUS_CHRISTI("corpusChristi"), SACRED_HEART("sacredHeart"), PETER_AND_PAUL("peterAndPaul"),
        TRANSFIGURATION("transfiguration"), ASSUMPTION("assumption"), OUR_LADY_OF_CZESTOCHOWA("ourLadyOfCzestochowa"),
        NATIVITY_OF_MARY("nativityOfMary"), OUR_LADY_OF_THE_ROSARY("ourLadyOfTheRosary"), ALL_SAINTS("allSaints"),
        ALL_SOULS("allSouls"), CHRIST_THE_KING("christTheKing"), FIRST_SUNDAY_OF_ADVENT("firstSundayOfAdvent"),
        IMMACULATE_CONCEPTION("immaculateConception"), CHRISTMAS("christmas"), ST_STEPHEN("stStephen");

        val titleKey: String get() = "lit_$key"

        /** The day of the feast in a year. With Polish the Ascension is on Sunday, as in Poland. */
        fun date(year: Int, language: AppLanguage = AppLanguage.ENGLISH): LocalDate {
            val easter = easter(year)
            val palmSunday = easter.minusDays(7)
            val divineMercy = easter.plusDays(7)
            val ash = easter.minusDays(46)
            /** A solemnity on a Sunday of Lent moves to the Monday */
            fun lentSunday(day: LocalDate) =
                if (day.isAfter(ash) && day.isBefore(palmSunday) && day.dayOfWeek == DayOfWeek.SUNDAY) day.plusDays(1) else day
            fun inHolyWeekOrOctave(day: LocalDate) = !day.isBefore(palmSunday) && !day.isAfter(divineMercy)
            return when (this) {
                MARY_MOTHER_OF_GOD -> LocalDate.of(year, 1, 1)
                EPIPHANY -> LocalDate.of(year, 1, 6)
                BAPTISM_OF_THE_LORD -> baptismOfTheLord(year)
                PRESENTATION -> LocalDate.of(year, 2, 2)
                ST_JOSEPH -> {
                    // In Holy Week it moves to the Saturday before Palm Sunday
                    val day = LocalDate.of(year, 3, 19)
                    if (!day.isBefore(palmSunday) && day.isBefore(easter)) palmSunday.minusDays(1) else lentSunday(day)
                }
                ANNUNCIATION -> {
                    // In Holy Week or the Easter octave it moves to the Monday after Divine Mercy Sunday
                    val day = LocalDate.of(year, 3, 25)
                    if (inHolyWeekOrOctave(day)) divineMercy.plusDays(1) else lentSunday(day)
                }
                ASH_WEDNESDAY -> ash
                PALM_SUNDAY -> palmSunday
                HOLY_THURSDAY -> easter.minusDays(3)
                GOOD_FRIDAY -> easter.minusDays(2)
                HOLY_SATURDAY -> easter.minusDays(1)
                EASTER -> easter
                EASTER_MONDAY -> easter.plusDays(1)
                DIVINE_MERCY -> divineMercy
                ST_ADALBERT -> LocalDate.of(year, 4, 23).let { if (inHolyWeekOrOctave(it)) divineMercy.plusDays(1) else it }
                OUR_LADY_QUEEN_OF_POLAND -> LocalDate.of(year, 5, 3)
                ST_STANISLAUS -> LocalDate.of(year, 5, 8)
                ASCENSION -> easter.plusDays(if (language == AppLanguage.POLISH) 42 else 39)
                PENTECOST -> easter.plusDays(49)
                TRINITY -> easter.plusDays(56)
                CORPUS_CHRISTI -> easter.plusDays(60)
                SACRED_HEART -> easter.plusDays(68)
                PETER_AND_PAUL -> LocalDate.of(year, 6, 29)
                TRANSFIGURATION -> LocalDate.of(year, 8, 6)
                ASSUMPTION -> LocalDate.of(year, 8, 15)
                OUR_LADY_OF_CZESTOCHOWA -> LocalDate.of(year, 8, 26)
                NATIVITY_OF_MARY -> LocalDate.of(year, 9, 8)
                OUR_LADY_OF_THE_ROSARY -> LocalDate.of(year, 10, 7)
                ALL_SAINTS -> LocalDate.of(year, 11, 1)
                ALL_SOULS -> LocalDate.of(year, 11, 2)
                CHRIST_THE_KING -> firstSundayOfAdvent(year).minusDays(7)
                FIRST_SUNDAY_OF_ADVENT -> firstSundayOfAdvent(year)
                IMMACULATE_CONCEPTION -> LocalDate.of(year, 12, 8)
                CHRISTMAS -> LocalDate.of(year, 12, 25)
                ST_STEPHEN -> LocalDate.of(year, 12, 26)
            }
        }

        companion object {
            /** The solemnities of Poland – shown with the Polish language */
            val polish = setOf(ST_ADALBERT, OUR_LADY_QUEEN_OF_POLAND, ST_STANISLAUS, OUR_LADY_OF_CZESTOCHOWA)

            /** The feasts of the calendar used with a language */
            fun all(language: AppLanguage): List<Feast> = entries.filter { it !in polish || language == AppLanguage.POLISH }
        }
    }

    /** The feasts of a day (usually none or one), in the calendar of a language */
    fun feasts(date: LocalDate, language: AppLanguage = AppLanguage.ENGLISH): List<Feast> =
        Feast.all(language).filter { it.date(date.year, language) == date }

    /** The next feasts from a day on (that day included), in date order */
    fun upcoming(from: LocalDate, count: Int, language: AppLanguage = AppLanguage.ENGLISH): List<Pair<Feast, LocalDate>> =
        listOf(from.year, from.year + 1).flatMap { y -> Feast.all(language).map { it to it.date(y, language) } }
            .filter { !it.second.isBefore(from) }
            .sortedBy { it.second }
            .take(count)

    /** The nine days before Divine Mercy Sunday: from Good Friday to the Saturday after Easter */
    fun isDivineMercyNovena(date: LocalDate): Boolean {
        val goodFriday = Feast.GOOD_FRIDAY.date(date.year)
        return !date.isBefore(goodFriday) && !date.isAfter(easter(date.year).plusDays(6))
    }
}
