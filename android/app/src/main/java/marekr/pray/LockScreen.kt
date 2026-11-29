package marekr.pray

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import androidx.compose.ui.graphics.toArgb
import androidx.core.app.NotificationCompat
import androidx.core.content.edit
import kotlinx.serialization.json.Json

/**
 * The prayer on the Lock Screen – the counterpart of the Live Activity on iOS: an ongoing notification
 * with the name of the current prayer, the beads, and back / next / text buttons.
 * By default only names are shown; the text appears after tapping the text button.
 * Off by default – turned on in settings.
 */
object PrayerLockScreen {
    const val ENABLED_KEY = "lockScreen"
    /** Whether the Lock Screen shows the prayer text (reset to hidden for every new prayer) */
    const val SHOWS_TEXT_KEY = "lockScreenText"
    private const val TEXT_PART_KEY = "lockScreenTextPart"
    private const val TEXT_PART_STEP_KEY = "lockScreenTextPartStep"
    /** The prayer shown on the Lock Screen */
    private const val SESSION_KEY = "lockScreenSession"

    private const val CHANNEL_ID = "prayer"
    private const val NOTIFICATION_ID = 100
    private const val ACTION_BACK = "marekr.pray.BACK"
    private const val ACTION_NEXT = "marekr.pray.NEXT"
    private const val ACTION_TEXT = "marekr.pray.TEXT"

    /** Lets the open prayer screen follow steps changed with the Lock Screen buttons */
    var onMoved: ((sessionId: String) -> Unit)? = null

    fun isEnabled(prefs: SharedPreferences) = prefs.getBoolean(ENABLED_KEY, false)

    // MARK: Called by the prayer screen

    /** A prayer screen appeared: shows its card, a new prayer starts with the text hidden */
    fun start(context: Context, session: PrayerSession, index: Int) {
        val prefs = Reminders.prefs(context)
        if (!isEnabled(prefs) || !Reminders.notificationsAllowed(context)) return
        if (prefs.getString(SESSION_KEY, null) != session.id) {
            prefs.edit {
                putString(SESSION_KEY, session.id)
                putBoolean(SHOWS_TEXT_KEY, false)
                putInt(TEXT_PART_KEY, 0)
                putInt(TEXT_PART_STEP_KEY, index)
            }
        }
        show(context, session, index)
    }

    /** The step changed in the app */
    fun update(context: Context, session: PrayerSession, index: Int) {
        val prefs = Reminders.prefs(context)
        if (prefs.getString(SESSION_KEY, null) == session.id && isEnabled(prefs)) show(context, session, index)
    }

    /** The prayer screen closed (finished or left) */
    fun end(context: Context) {
        Reminders.prefs(context).edit { remove(SESSION_KEY) }
        context.getSystemService(NotificationManager::class.java).cancel(NOTIFICATION_ID)
    }

    // MARK: Lock Screen buttons

    internal fun handle(context: Context, action: String?) {
        val prefs = Reminders.prefs(context)
        val id = prefs.getString(SESSION_KEY, null) ?: return
        val loc = Localizer(context, prefs)
        val session = sessionFor(id, context, prefs, loc) ?: return end(context)
        val progress = SessionProgress(prefs)
        val old = progress.index(id).coerceIn(0, session.steps.lastIndex)

        when (action) {
            ACTION_TEXT -> prefs.edit {
                putBoolean(SHOWS_TEXT_KEY, !prefs.getBoolean(SHOWS_TEXT_KEY, false))
                putInt(TEXT_PART_KEY, 0)
                putInt(TEXT_PART_STEP_KEY, old)
            }
            ACTION_BACK, ACTION_NEXT -> {
                val delta = if (action == ACTION_NEXT) 1 else -1
                // With the text shown, the buttons first go through the parts of a long prayer.
                // The app's progress does not change – for the app it is still one step.
                if (prefs.getBoolean(SHOWS_TEXT_KEY, false)) {
                    val parts = PrayerTextParts.split(stepText(session.steps[old], session, context, prefs, loc))
                    val part = textPart(prefs, old) + delta
                    if (part in parts.indices) {
                        prefs.edit { putInt(TEXT_PART_KEY, part); putInt(TEXT_PART_STEP_KEY, old) }
                        return show(context, session, old)
                    }
                }
                val new = (old + delta).coerceIn(0, session.steps.lastIndex)
                if (new == old) return
                progress.save(id, new)
                prefs.edit { putInt(TEXT_PART_KEY, 0); putInt(TEXT_PART_STEP_KEY, new) }
                onMoved?.invoke(id)
            }
        }
        show(context, session, progress.index(id).coerceIn(0, session.steps.lastIndex))
    }

    // MARK: The card

    private fun show(context: Context, session: PrayerSession, index: Int) {
        val prefs = Reminders.prefs(context)
        val loc = Localizer(context, prefs)
        val step = session.steps[index]
        val showsText = prefs.getBoolean(SHOWS_TEXT_KEY, false)
        val parts = if (showsText) PrayerTextParts.split(stepText(step, session, context, prefs, loc)) else emptyList()
        val part = textPart(prefs, index).coerceIn(0, maxOf(parts.lastIndex, 0))

        var title = loc.title(session.titleKey)
        session.mysterySet?.let { title += " · ${loc.string(it.titleKey)}" }
        val sectionKind = session.sections.firstOrNull { section -> section.steps.any { it.id == step.id } }?.kind
            ?: StepSection.Kind.Intro
        val beads = step.beadTotal?.let { total -> "●".repeat(step.beadFilled) + "○".repeat(total - step.beadFilled) }
        val line = listOfNotNull(loc.sectionTitle(sectionKind, session), session.beadLabel(step)).joinToString(" · ")
        val isLast = index == session.steps.lastIndex

        val manager = context.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(CHANNEL_ID, loc.string("ui_lock_screen"), NotificationManager.IMPORTANCE_LOW).apply {
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                setShowBadge(false)
            }
        )
        val open = PendingIntent.getActivity(context, 0, Intent(context, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP), PendingIntent.FLAG_IMMUTABLE)

        val body = when {
            parts.isNotEmpty() -> parts[part] + if (parts.size > 1) "\n${"•".repeat(part + 1)}${"◦".repeat(parts.size - part - 1)}" else ""
            isLast -> listOfNotNull(beads, line, loc.string("ui_finish_in_app")).joinToString("\n")
            else -> listOfNotNull(beads, line).joinToString("\n")
        }
        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notification)
            .setColor(session.tint.toArgb())
            .setContentTitle(loc.string(step.titleKey, session.domain))
            .setContentText(if (parts.isNotEmpty()) parts[part] else line)
            .setSubText(title)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setProgress(session.steps.size, index + 1, false)
            .setContentIntent(open)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setCategory(NotificationCompat.CATEGORY_PROGRESS)
            .addAction(0, loc.string("ui_back"), action(context, ACTION_BACK))
            .addAction(0, loc.string(if (showsText) "ui_hide_text" else "ui_show_text"), action(context, ACTION_TEXT))
            .addAction(0, loc.string("ui_next"), action(context, ACTION_NEXT))
            .build()
        manager.notify(NOTIFICATION_ID, notification)
    }

    private fun action(context: Context, name: String): PendingIntent =
        PendingIntent.getBroadcast(context, name.hashCode(),
            Intent(context, PrayerLockScreenReceiver::class.java).setAction(name),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    /** The remembered text part, if it belongs to this step (a different step starts at its first part) */
    private fun textPart(prefs: SharedPreferences, index: Int) =
        if (prefs.getInt(TEXT_PART_STEP_KEY, -1) == index) prefs.getInt(TEXT_PART_KEY, 0) else 0

    /** The full text of a step – the prayer, the rose intention or the Hail Mary with its addition */
    private fun stepText(step: PrayerStep, session: PrayerSession, context: Context, prefs: SharedPreferences, loc: Localizer): String {
        val text = loc.stepBody(step, session)
        if (step.additionKey == null) return text
        val additions = RosaryAdditions(context, prefs)
        val seed = SessionProgress(prefs).startDate(session.id) ?: 0L
        val addition = additions.addition(step, session, loc, seed) ?: ""
        return RosaryAdditions.compose(text, addition, loc.language(session.domain), includesRest(step, session))
    }

    private val json = Json { ignoreUnknownKeys = true }

    /** Rebuilds a prayer from its identifier (as stored in the log and in progress keys) */
    fun sessionFor(id: String, context: Context, prefs: SharedPreferences, loc: Localizer): PrayerSession? {
        if (id == "chaplet") return Sessions.chaplet(loc.language(LanguageDomain.CHAPLET), loc)
        if (SessionInfo.isRose(id)) {
            val roses = prefs.getString(RoseMembership.LIST_KEY, null)
                ?.let { runCatching { json.decodeFromString<List<RoseMembership>>(it) }.getOrNull() }.orEmpty()
            return roses.firstOrNull { it.sessionId == id }?.let { Sessions.rose(it) }
        }
        val set = SessionInfo.mysterySet(id) ?: return null
        return when {
            id.startsWith("rosary.") -> Sessions.rosary(set)
            id.startsWith(SessionInfo.ADDITIONS_PREFIX) -> RosaryAdditions(context, prefs).let {
                Sessions.rosaryWithAdditions(set, it.mode, it.form)
            }
            id.startsWith("pompeian.") -> Sessions.pompeianPart(set)
            else -> null
        }
    }
}

/** Splits long prayer texts into parts that fit the Lock Screen in a readable font */
object PrayerTextParts {
    const val MAX_LENGTH = 240

    /** Parts of similar length, broken after a sentence or a clause where possible, never inside a word */
    fun split(text: String, maxLength: Int = MAX_LENGTH): List<String> {
        if (text.length <= maxLength) return listOf(text)
        val count = Math.ceil(text.length.toDouble() / maxLength).toInt()
        val target = text.length / count
        val parts = mutableListOf<String>()
        var current = ""
        for (word in text.split(" ").filter { it.isNotEmpty() }) {
            // The next word would not fit – break before it
            if (current.isNotEmpty() && current.length + 1 + word.length > maxLength) {
                parts += current
                current = ""
            }
            current = if (current.isEmpty()) word else "$current $word"
            // Prefer breaking after a sentence near the target length, or after a clause once it is reached
            val endsSentence = word.last() in ".!?;:"
            val endsClause = word.last() == ','
            if (parts.size < count - 1 && ((endsSentence && current.length >= target * 3 / 4) || (endsClause && current.length >= target))) {
                parts += current
                current = ""
            }
        }
        if (current.isNotEmpty()) parts += current
        return parts
    }
}

/** The back / next / text buttons on the Lock Screen */
class PrayerLockScreenReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = PrayerLockScreen.handle(context, intent.action)
}
