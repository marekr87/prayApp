package marekr.pray

import android.content.SharedPreferences
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.content.edit
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.util.UUID

// MARK: - Pompeian novena progress (54 days)

@Serializable
data class PompeianProgress(
    val day: Int = 1,
    /** Rosary parts prayed today (MysterySet rawValue) */
    val done: List<String> = emptyList(),
) {
    val isFinished: Boolean get() = day > TOTAL_DAYS
    val isPetition: Boolean get() = day <= PETITION_DAYS
    val displayDay: Int get() = minOf(day, TOTAL_DAYS)

    /** 0…1 – a whole day counts as three parts */
    val fraction: Float
        get() {
            val completedDays = minOf(day - 1, TOTAL_DAYS).toFloat()
            val partial = if (isFinished) 0f else done.size.toFloat() / MysterySet.pompeianParts.size
            return (completedDays + partial) / TOTAL_DAYS
        }

    /** Records a finished part; a day is complete when all three parts are prayed */
    fun completing(set: MysterySet): PompeianProgress = completingWithKind(set).first

    /** The new progress and what was completed (a part or the whole day) */
    fun completingWithKind(set: MysterySet): Pair<PompeianProgress, PrayerCompletion.Kind> {
        if (isFinished) return this to PrayerCompletion.Kind.PompeianPart(set, TOTAL_DAYS, MysterySet.pompeianParts.size)
        val newDone = if (set.rawValue in done) done else done + set.rawValue
        return if (newDone.containsAll(MysterySet.pompeianParts.map { it.rawValue })) {
            PompeianProgress(day = day + 1) to PrayerCompletion.Kind.PompeianDay(day)
        } else {
            copy(done = newDone) to PrayerCompletion.Kind.PompeianPart(set, day, newDone.size)
        }
    }

    companion object {
        const val TOTAL_DAYS = 54
        const val PETITION_DAYS = 27
    }
}

// MARK: - Finished prayer (for the summary and sharing)

data class PrayerCompletion(val kind: Kind, val date: Long = System.currentTimeMillis()) {
    sealed interface Kind {
        data class Rosary(val set: MysterySet) : Kind
        /** The rosary with additions */
        data class Additions(val set: MysterySet) : Kind
        data object Chaplet : Kind
        /** A novena part; the day and how many parts of that day have been prayed */
        data class PompeianPart(val set: MysterySet, val day: Int, val partsDone: Int) : Kind
        /** A whole novena day completed (all three parts) */
        data class PompeianDay(val day: Int) : Kind
        /** The daily decade of a rose of the Living Rosary */
        data class Rose(val mystery: RoseMystery, val roseId: String) : Kind
        /** Another prayer by its log id: the Angelus, the Regina Caeli, a litany, the Way of the Cross */
        data class Prayer(val id: String) : Kind
    }

    /** Prayer identifier as in the log (for name, icon and color) */
    val sessionId: String
        get() = when (kind) {
            is Kind.Rosary -> "rosary.${kind.set.rawValue}"
            is Kind.Additions -> "${SessionInfo.ADDITIONS_PREFIX}${kind.set.rawValue}"
            Kind.Chaplet -> "chaplet"
            is Kind.PompeianPart -> "pompeian.${kind.set.rawValue}"
            is Kind.PompeianDay -> "pompeian.glorious"
            is Kind.Rose -> "rose.${kind.roseId}"
            is Kind.Prayer -> kind.id
        }
}

// MARK: - Log of finished prayers

@Serializable
data class PrayerLogEntry(
    val id: String = UUID.randomUUID().toString(),
    /** Epoch milliseconds */
    val date: Long,
    /** e.g. "rosary.glorious", "chaplet", "pompeian.joyfull" */
    val sessionId: String,
    /** When the prayer was started */
    val startedAt: Long? = null,
    /** Marked as prayed outside the app (e.g. in church) instead of going through the steps */
    val outsideApp: Boolean? = null,
    /** Added afterwards to an earlier day – the time of day is not known (stored as midday) */
    val timeUnknown: Boolean? = null,
    /** For the decade of the Living Rosary: which mystery it was (e.g. "sorrowful.3") */
    val roseMystery: String? = null,
    /** The intention the prayer was offered for – its id and its words at that time
     *  (kept in the history even if the intention is later changed or deleted) */
    val intentionId: String? = null,
    val intention: String? = null,
) {
    val day: LocalDate get() = Instant.ofEpochMilli(date).atZone(ZoneId.systemDefault()).toLocalDate()

    /** A prayer started and finished on the same day – counts towards prayer days */
    val countsAsPrayerDay: Boolean
        get() = startedAt == null ||
            Instant.ofEpochMilli(startedAt).atZone(ZoneId.systemDefault()).toLocalDate() == day
}

// MARK: - Calculations on the log

object PrayerLog {
    /** Days on which at least one prayer was started and finished on the same day */
    fun prayerDays(log: List<PrayerLogEntry>): Set<LocalDate> =
        log.filter { it.countsAsPrayerDay }.map { it.day }.toSet()

    /** Number of consecutive prayer days (up to today or yesterday); one missed day a month is protected */
    fun streak(days: Set<LocalDate>, today: LocalDate = LocalDate.now()): Int = streak(latestRun(days, grace = true), today)

    /**
     * The run of consecutive days ending at the latest prayer day – computed once when the log changes.
     * With `grace`, one missed day a month between prayer days is protected (StreakGrace).
     */
    fun latestRun(days: Set<LocalDate>, grace: Boolean = false): PrayerRun? {
        val last = days.maxOrNull() ?: return null
        var length = 0
        val usedMonths = mutableSetOf<Int>()
        var day: LocalDate = last
        while (true) {
            if (day in days) {
                length++
            } else if (grace && day.minusDays(1) in days && StreakGrace.canBridge(day, usedMonths)) {
                // A single missed day inside the run
                length++
                usedMonths += StreakGrace.monthKey(day)
            } else {
                break
            }
            day = day.minusDays(1)
        }
        val next = last.plusDays(1)
        val graceDay = if (grace && StreakGrace.canBridge(next, usedMonths)) next else null
        return PrayerRun(last, length, graceDay)
    }

    /** The current streak: the latest run counts while it ends today or yesterday */
    fun streak(run: PrayerRun?, today: LocalDate = LocalDate.now()): Int {
        run ?: return 0
        val yesterday = today.minusDays(1)
        if (run.lastDay == today || run.lastDay == yesterday) return run.length
        // Yesterday was missed, but it is protected: today can still continue the run
        if (run.graceDay == yesterday) return run.length
        return 0
    }
}

data class PrayerRun(
    val lastDay: LocalDate,
    val length: Int,
    /** The missed day right after the run that would still be protected – while it is yesterday, the run goes on */
    val graceDay: LocalDate? = null,
)

/**
 * Protecting the streak: one missed day in a calendar month does not break it and counts as a day
 * of the run. Only days from `SINCE` on – earlier runs stay as they were, so the streak
 * achievements (and the cards they bring) earned before do not change.
 */
object StreakGrace {
    val SINCE: LocalDate = LocalDate.of(2027, 2, 1)

    /** Whether the missed day can be protected, when the run already protected days in `usedMonths` */
    fun canBridge(missed: LocalDate, usedMonths: Set<Int>): Boolean =
        !missed.isBefore(SINCE) && monthKey(missed) !in usedMonths

    fun monthKey(day: LocalDate): Int = day.year * 12 + day.monthValue
}

// MARK: - App state

/** Counters, the novena progress and the log of finished prayers – stored like on iOS (the same keys). */
class AppState(
    private val prefs: SharedPreferences,
    /** The cards of the collection (CardCollection.all) */
    val cards: List<Card> = emptyList(),
) {

    var completedRosaries by mutableIntStateOf(prefs.getInt("completedRosaries", 0))
        private set
    var completedChaplets by mutableIntStateOf(prefs.getInt("completedChaplets", 0))
        private set
    var pompeian by mutableStateOf(load("pompeian") ?: PompeianProgress())
        private set
    var log by mutableStateOf(load<List<PrayerLogEntry>>("prayerLog") ?: emptyList())
        private set

    /** The most recently finished prayer – shows a summary with sharing */
    var completion by mutableStateOf<PrayerCompletion?>(null)
    /** Set after a prayer when it is a good moment to ask for a rating (see ReviewPrompt) */
    var wantsReview by mutableStateOf(false)
    /** Achievements unlocked by the latest prayers – shown as a toast */
    var newlyUnlocked by mutableStateOf<List<String>>(emptyList())
        private set

    // Computed once whenever the log changes – screens read them on every redraw
    val achievements: Map<String, AchievementStatus> by derivedStateOf { Achievements.evaluate(log) }
    val prayerDays: Set<LocalDate> by derivedStateOf { PrayerLog.prayerDays(log) }
    val latestRun: PrayerRun? by derivedStateOf { PrayerLog.latestRun(prayerDays, grace = true) }
    val streak: Int get() = PrayerLog.streak(latestRun)
    /** The cards of the collection gathered so far and when (computed from the log, like the achievements) */
    val cardUnlocks: Map<String, Long> by derivedStateOf { CardCollection.unlocks(log, achievements, cards) }
    /** Cards that were just collected – shown one after another */
    var newCards by mutableStateOf<List<String>>(emptyList())
        private set

    fun dismissFirstCard() {
        newCards = newCards.drop(1)
    }

    /** For the notification about the saint of the day: the saints already in the collection */
    fun rememberCollectedSaints() {
        val saints = cards.filter { it.category == CardCategory.SAINTS && it.id in cardUnlocks }.map { it.id }
        prefs.edit { putStringSet(ReminderKeys.COLLECTED_SAINTS, saints.toSet()) }
    }
    /** Yesterday was missed but is protected (StreakGrace), so a prayer today continues the streak */
    val isStreakProtected: Boolean get() = latestRun?.graceDay == LocalDate.now().minusDays(1)
    val isTodayPrayerDay: Boolean get() = LocalDate.now() in prayerDays

    // MARK: Intentions

    /** The user's own prayer intentions, newest first */
    var intentions by mutableStateOf(load<List<PrayerIntention>>(PrayerIntention.STORAGE_KEY) ?: emptyList())
        private set

    val intentionChoice = IntentionChoice(prefs)

    /** Adds an intention and returns it (null for empty text) */
    fun addIntention(text: String): PrayerIntention? {
        val trimmed = text.trim()
        if (trimmed.isEmpty()) return null
        val intention = PrayerIntention(text = trimmed)
        saveIntentions(listOf(intention) + intentions)
        return intention
    }

    fun updateIntention(id: String, change: (PrayerIntention) -> PrayerIntention) =
        saveIntentions(intentions.map { if (it.id == id) change(it).copy(modified = System.currentTimeMillis()) else it })

    /** Prayers already offered for the intention stay in the history with its words */
    fun removeIntention(id: String) {
        saveIntentions(intentions.filter { it.id != id })
        intentionChoice.forgetEverywhere(id)
    }

    /** How many prayers were offered for an intention */
    fun prayerCount(intentionId: String): Int = log.count { it.intentionId == intentionId }

    private fun saveIntentions(new: List<PrayerIntention>) {
        if (new == intentions) return
        intentions = new
        save(PrayerIntention.STORAGE_KEY, intentions)
    }

    // MARK: Roses of the Living Rosary

    /** The roses the user belongs to (in the order they were added) */
    var roses by mutableStateOf(load<List<RoseMembership>>(RoseMembership.LIST_KEY) ?: emptyList())
        private set

    /** The counter and achievements of each rose, recomputed when the log or the roses change */
    private val roseSummaries: Map<String, RoseSummary> by derivedStateOf {
        roses.associate { it.id to RoseSummary.of(log, it.id) }
    }

    fun rose(id: String): RoseMembership? = roses.firstOrNull { it.id == id }

    fun roseSummary(id: String): RoseSummary = roseSummaries[id] ?: RoseSummary()

    fun addRose(rose: RoseMembership) = saveRoses(roses + rose)

    /** Changes one rose in place */
    fun updateRose(id: String, change: (RoseMembership) -> RoseMembership) =
        saveRoses(roses.map { if (it.id == id) change(it) else it })

    /** Leaving a rose keeps its decades in the history */
    fun removeRose(id: String) {
        saveRoses(roses.filter { it.id != id })
        progress.clear("rose.$id")
    }

    private fun saveRoses(newRoses: List<RoseMembership>) {
        if (newRoses == roses) return
        roses = newRoses
        save(RoseMembership.LIST_KEY, roses)
    }

    fun finishRose(id: String, outsideApp: Boolean) {
        val rose = rose(id) ?: return
        val mystery = rose.mystery()
        record(rose.sessionId, outsideApp, roseMystery = mystery.id)
        completion = PrayerCompletion(PrayerCompletion.Kind.Rose(mystery, id))
    }

    fun dismissFirstUnlocked() {
        newlyUnlocked = newlyUnlocked.drop(1)
    }

    fun entries(day: LocalDate): List<PrayerLogEntry> = log.filter { it.day == day }.sortedBy { it.date }

    // MARK: Finishing prayers

    fun finishRosary(set: MysterySet, outsideApp: Boolean) {
        completedRosaries++
        prefs.edit { putInt("completedRosaries", completedRosaries) }
        record("rosary.${set.rawValue}", outsideApp)
        completion = PrayerCompletion(PrayerCompletion.Kind.Rosary(set))
    }

    /** The rosary with additions – counted as a rosary too */
    fun finishRosaryWithAdditions(set: MysterySet, outsideApp: Boolean) {
        completedRosaries++
        prefs.edit { putInt("completedRosaries", completedRosaries) }
        record("${SessionInfo.ADDITIONS_PREFIX}${set.rawValue}", outsideApp)
        completion = PrayerCompletion(PrayerCompletion.Kind.Additions(set))
    }

    /** The Angelus or the Regina Caeli – the same summary with sharing as after the other prayers */
    fun finishAngelus(sessionId: String, outsideApp: Boolean) = finishPrayer(sessionId, outsideApp)

    /** A prayer without counters of its own (the Angelus, a litany, the Way of the Cross) */
    fun finishPrayer(sessionId: String, outsideApp: Boolean) {
        record(sessionId, outsideApp)
        completion = PrayerCompletion(PrayerCompletion.Kind.Prayer(sessionId))
    }

    fun finishChaplet(outsideApp: Boolean) {
        completedChaplets++
        prefs.edit { putInt("completedChaplets", completedChaplets) }
        record("chaplet", outsideApp)
        completion = PrayerCompletion(PrayerCompletion.Kind.Chaplet)
    }

    fun finishPompeianPart(set: MysterySet, outsideApp: Boolean) {
        record("pompeian.${set.rawValue}", outsideApp)
        val wasFinished = pompeian.isFinished
        val (newProgress, kind) = pompeian.completingWithKind(set)
        pompeian = newProgress
        if (!wasFinished) save("pompeian", pompeian)
        completion = PrayerCompletion(kind)
    }

    /** A prayer finished on the watch – into the history, as if prayed in the app (each one once) */
    fun finishFromWatch(sessionId: String, startedAt: Long?, finishedAt: Long) {
        if (log.any { it.sessionId == sessionId && kotlin.math.abs(it.date - finishedAt) < 1000 }) return
        if (SessionInfo.isRosary(sessionId) || sessionId == "chaplet") adjustCounter(sessionId, 1)
        // A part of the Pompeian novena moves the novena on, as on the phone
        val novenaPart = sessionId.removePrefix("pompeian.").takeIf { sessionId.startsWith("pompeian.") }?.let { MysterySet.fromRaw(it) }
        if (novenaPart != null) {
            record(sessionId, outsideApp = false, at = finishedAt, knownStart = startedAt)
            val wasFinished = pompeian.isFinished
            pompeian = pompeian.completing(novenaPart)
            if (!wasFinished) save("pompeian", pompeian)
            return
        }
        // A decade of the Living Rosary keeps the mystery of that day
        val rose = SessionInfo.roseId(sessionId)?.let { rose(it) }
        val day = java.time.Instant.ofEpochMilli(finishedAt).atZone(ZoneId.systemDefault()).toLocalDate()
        record(sessionId, outsideApp = false, at = finishedAt, roseMystery = rose?.mystery(day)?.id, knownStart = startedAt)
    }

    fun isPompeianPartDone(set: MysterySet) = set.rawValue in pompeian.done

    fun resetPompeian() {
        pompeian = PompeianProgress()
        MysterySet.pompeianParts.forEach { progress.clear("pompeian.${it.rawValue}") }
        save("pompeian", pompeian)
    }

    // MARK: Prayers added afterwards

    /** Prayers can be added to today and to past days, never to the future */
    fun canAddPrayer(day: LocalDate) = !day.isAfter(LocalDate.now())

    /**
     * Records a prayer prayed outside the app on an earlier day (or today).
     * Prayer days, the streak and the achievements are computed from the log, so they update by themselves.
     */
    fun addPrayerAfterwards(sessionId: String, day: LocalDate) {
        val roseOfEntry = SessionInfo.roseId(sessionId)?.let { rose(it) }
        if ((sessionId !in ADDABLE_SESSION_IDS && roseOfEntry == null) || !canAddPrayer(day)) return
        val isToday = day == LocalDate.now()
        // Today: the current time; an earlier day: midday (the real time is not known)
        val date = if (isToday) System.currentTimeMillis()
            else day.atTime(12, 0).atZone(ZoneId.systemDefault()).toInstant().toEpochMilli()
        adjustCounter(sessionId, 1)
        // The decade of the rose keeps the mystery that was prayed on that day
        record(sessionId, outsideApp = true, at = date, timeUnknown = !isToday, roseMystery = roseOfEntry?.mystery(day)?.id)
    }

    /** Only entries marked outside the app can be removed – prayers finished in the app stay */
    fun canRemove(entry: PrayerLogEntry) =
        entry.outsideApp == true && (entry.sessionId in ADDABLE_SESSION_IDS || SessionInfo.isRose(entry.sessionId))

    fun remove(entry: PrayerLogEntry) {
        if (!canRemove(entry)) return
        log = log.filter { it.id != entry.id }
        adjustCounter(entry.sessionId, -1)
        save("prayerLog", log)
    }

    private fun adjustCounter(sessionId: String, delta: Int) {
        if (sessionId == "chaplet") {
            completedChaplets = maxOf(completedChaplets + delta, 0)
            prefs.edit { putInt("completedChaplets", completedChaplets) }
        } else if (SessionInfo.isRosary(sessionId)) {
            completedRosaries = maxOf(completedRosaries + delta, 0)
            prefs.edit { putInt("completedRosaries", completedRosaries) }
        }
    }

    private fun record(
        sessionId: String,
        outsideApp: Boolean,
        at: Long = System.currentTimeMillis(),
        timeUnknown: Boolean = false,
        roseMystery: String? = null,
        /** A prayer prayed on the watch brings its own start */
        knownStart: Long? = null,
    ) {
        val before = unlockedIds(achievements)
        val cardsBefore = cardUnlocks.keys
        // A prayer marked as prayed elsewhere was prayed at that time, whenever it was opened in the app
        val startedAt = knownStart ?: if (outsideApp) at else progress.startDate(sessionId)
        // The intention chosen while praying (if it still exists) goes with the prayer into the history
        val intention = intentionChoice.chosen(sessionId)?.let { id -> intentions.firstOrNull { it.id == id } }
        intentionChoice.clear(sessionId)
        log = log + PrayerLogEntry(date = at, sessionId = sessionId, startedAt = startedAt,
            outsideApp = if (outsideApp) true else null, timeUnknown = if (timeUnknown) true else null,
            roseMystery = roseMystery, intentionId = intention?.id, intention = intention?.text)
        val after = unlockedIds(achievements)
        newlyUnlocked = newlyUnlocked + Achievements.all.map { it.id }.filter { it in after && it !in before }
        // A day with achievements can bring several cards – a handful of messages is enough
        newCards = (newCards + cards.map { it.id }.filter { it in cardUnlocks && it !in cardsBefore }).take(5)
        rememberCollectedSaints()
        if (!outsideApp && ReviewPrompt.shouldAsk(prefs, prayerDays.size, streak)) wantsReview = true
        save("prayerLog", log)
    }

    private fun unlockedIds(statuses: Map<String, AchievementStatus>) =
        statuses.values.filter { it.isUnlocked }.map { it.achievement.id }.toSet()

    // MARK: Remembered step within a prayer

    val progress = SessionProgress(prefs)

    // MARK: Storage

    private inline fun <reified T> load(key: String): T? =
        prefs.getString(key, null)?.let { runCatching { json.decodeFromString<T>(it) }.getOrNull() }

    private inline fun <reified T> save(key: String, value: T) {
        prefs.edit { putString(key, json.encodeToString(value)) }
    }

    companion object {
        private val json = Json { ignoreUnknownKeys = true }

        /**
         * Prayers that can be added to a past day. The Pompeian novena is left out:
         * its progress is a day count of its own, which an entry added later would not match.
         */
        val ADDABLE_SESSION_IDS: List<String> = MysterySet.entries.map { "rosary.${it.rawValue}" } +
            MysterySet.entries.map { "${SessionInfo.ADDITIONS_PREFIX}${it.rawValue}" } + "chaplet"
    }
}

/** One state for the whole app – the screens and the connection to the watch share it */
object AppHolder {
    private var state: AppState? = null

    fun state(context: android.content.Context): AppState = state ?: synchronized(this) {
        state ?: AppState(context.getSharedPreferences("pray", android.content.Context.MODE_PRIVATE),
            CardCollection.all(context.applicationContext)).also { state = it }
    }
}

/** The step the user stopped at in each prayer, and when the current run was started */
class SessionProgress(private val prefs: SharedPreferences) {
    fun index(id: String): Int = prefs.getInt("progress.$id", 0)

    /** When the user last moved within this prayer */
    fun lastActivity(id: String): Long? = prefs.getLong("progressDate.$id", -1).takeIf { it >= 0 }

    fun startDate(id: String): Long? = prefs.getLong("progressStart.$id", -1).takeIf { it >= 0 }

    /** Records the start; at step 0 the start is set to now, so a prayer left untouched does not break the day counter */
    fun markStarted(id: String, index: Int) {
        if (index == 0 || startDate(id) == null) prefs.edit { putLong("progressStart.$id", System.currentTimeMillis()) }
    }

    fun save(id: String, index: Int) {
        prefs.edit {
            putInt("progress.$id", index)
            putLong("progressDate.$id", System.currentTimeMillis())
        }
    }

    fun clear(id: String) {
        prefs.edit {
            remove("progress.$id")
            remove("progressDate.$id")
            remove("progressStart.$id")
        }
    }
}
