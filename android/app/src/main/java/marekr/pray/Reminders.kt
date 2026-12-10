package marekr.pray

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.edit
import kotlinx.serialization.json.Json
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.LocalTime
import java.time.ZoneId

/**
 * Reminders: a daily one, an evening one for a prayer started today and not finished, and for the
 * Living Rosary a daily one plus a notice on each rose's change day with the new mystery.
 *
 * Each reminder is one alarm for its next time. The text is built only when it fires, in the language
 * chosen at that moment, and the next alarm is set then (so repeating reminders keep going).
 */
object Reminders {
    private const val CHANNEL_ID = "reminders"
    private const val EXTRA_KIND = "kind"
    private const val EXTRA_ROSE = "rose"
    /** Identifiers of the rose change alarms currently set (also of roses left since then) */
    private const val SCHEDULED_ROSES_KEY = "scheduledRoseNotifications"
    /** A window of a few minutes – Android lets the app set such alarms without the exact-alarm permission */
    private const val WINDOW_MILLIS = 5 * 60 * 1000L

    private enum class Kind(val requestCode: Int) { DAILY(1), UNFINISHED(2), ROSE_DAILY(3), ROSE_CHANGE(4), ANGELUS(5), SAINT(6) }

    /** The screen a notification opens (a route in MainActivity) */
    const val EXTRA_ROUTE = "route"

    fun prefs(context: Context): SharedPreferences = context.getSharedPreferences("pray", Context.MODE_PRIVATE)

    fun notificationsAllowed(context: Context) = NotificationManagerCompat.from(context).areNotificationsEnabled()

    // MARK: Scheduling

    fun rescheduleAll(context: Context) {
        val prefs = prefs(context)
        val now = LocalDateTime.now()

        // Daily reminder at the chosen time
        set(context, Kind.DAILY, null,
            if (prefs.getBoolean(ReminderKeys.DAILY_ON, false)) nextTime(now, time(prefs, ReminderKeys.DAILY_TIME, ReminderKeys.DEFAULT_DAILY_TIME)) else null)

        // The Angelus at noon (or the chosen time) – the Regina Caeli in the Easter season, decided when it fires
        set(context, Kind.ANGELUS, null,
            if (prefs.getBoolean(ReminderKeys.ANGELUS_ON, false)) nextTime(now, time(prefs, ReminderKeys.ANGELUS_TIME, ReminderKeys.DEFAULT_ANGELUS_TIME)) else null)

        // The saints of the collection on their memorials – checked when it fires, every morning
        set(context, Kind.SAINT, null,
            if (prefs.getBoolean(ReminderKeys.SAINT_ON, false)) nextTime(now, time(prefs, ReminderKeys.SAINT_TIME, ReminderKeys.DEFAULT_SAINT_TIME)) else null)

        // Evening reminder if a prayer started today has not been finished
        set(context, Kind.UNFINISHED, null, if (prefs.getBoolean(ReminderKeys.UNFINISHED_ON, false)) unfinishedTime(prefs, now) else null)

        // The Living Rosary: one daily reminder for all roses and, for each rose, its next change day
        val roses = roses(prefs)
        val roseOn = prefs.getBoolean(ReminderKeys.ROSE_ON, false) && roses.isNotEmpty()
        val roseTime = time(prefs, ReminderKeys.ROSE_TIME, ReminderKeys.DEFAULT_ROSE_TIME)
        set(context, Kind.ROSE_DAILY, null, if (roseOn) nextTime(now, roseTime) else null)

        val previous = prefs.getStringSet(SCHEDULED_ROSES_KEY, emptySet()).orEmpty()
        previous.forEach { set(context, Kind.ROSE_CHANGE, it, null) }
        val scheduled = mutableSetOf<String>()
        if (roseOn) {
            for (rose in roses) {
                val fire = rose.nextChange(now.toLocalDate()).atTime(roseTime)
                if (fire.isAfter(now)) {
                    set(context, Kind.ROSE_CHANGE, rose.id, fire)
                    scheduled += rose.id
                }
            }
        }
        prefs.edit { putStringSet(SCHEDULED_ROSES_KEY, scheduled) }
    }

    /** Today at that time if it is still ahead, otherwise tomorrow */
    private fun nextTime(now: LocalDateTime, time: LocalTime): LocalDateTime {
        val today = now.toLocalDate().atTime(time)
        return if (today.isAfter(now)) today else today.plusDays(1)
    }

    /** The prayer started today and left unfinished most recently (null when there is none) */
    private fun latestUnfinished(prefs: SharedPreferences): String? {
        val progress = SessionProgress(prefs)
        val today = LocalDate.now()
        return (SessionInfo.allIds + roses(prefs).map { it.sessionId })
            .filter { progress.index(it) > 0 && progress.lastActivity(it)?.let(::dayOf) == today }
            .maxByOrNull { progress.lastActivity(it) ?: 0L }
    }

    private fun unfinishedTime(prefs: SharedPreferences, now: LocalDateTime): LocalDateTime? {
        latestUnfinished(prefs) ?: return null
        val fire = now.toLocalDate().atTime(time(prefs, ReminderKeys.UNFINISHED_TIME, ReminderKeys.DEFAULT_UNFINISHED_TIME))
        if (fire.isAfter(now)) return fire
        // The chosen time has already passed – remind once more at 23:30 if that is still before midnight
        val late = now.toLocalDate().atTime(23, 30)
        return if (late.isAfter(now.plusMinutes(1))) late else null
    }

    /** Sets the alarm of one reminder, or removes it when `at` is null */
    private fun set(context: Context, kind: Kind, roseId: String?, at: LocalDateTime?) {
        val intent = Intent(context, ReminderReceiver::class.java).apply {
            putExtra(EXTRA_KIND, kind.name)
            putExtra(EXTRA_ROSE, roseId)
            // Each rose has its own alarm
            data = android.net.Uri.parse("pray://reminder/${kind.name}/${roseId.orEmpty()}")
        }
        val pending = PendingIntent.getBroadcast(context, kind.requestCode, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val alarms = context.getSystemService(AlarmManager::class.java)
        if (at == null) {
            alarms.cancel(pending)
            return
        }
        val millis = at.atZone(ZoneId.systemDefault()).toInstant().toEpochMilli()
        alarms.setWindow(AlarmManager.RTC_WAKEUP, millis, WINDOW_MILLIS, pending)
    }

    // MARK: Showing

    internal fun fire(context: Context, intent: Intent) {
        val prefs = prefs(context)
        val loc = Localizer(context, prefs)
        val kind = runCatching { Kind.valueOf(intent.getStringExtra(EXTRA_KIND).orEmpty()) }.getOrNull()
        val text = when (kind) {
            Kind.DAILY -> loc.string("notif_daily_body").takeIf { prefs.getBoolean(ReminderKeys.DAILY_ON, false) }
            // Checked again now – the prayer may have been finished in the meantime
            Kind.UNFINISHED -> latestUnfinished(prefs)?.takeIf { prefs.getBoolean(ReminderKeys.UNFINISHED_ON, false) }
                ?.let { loc.string("notif_unfinished_body").replace("%@", sessionName(loc, prefs, it)) }
            Kind.ROSE_DAILY -> loc.string("notif_rose_daily").takeIf { prefs.getBoolean(ReminderKeys.ROSE_ON, false) }
            Kind.ROSE_CHANGE -> {
                val roses = roses(prefs)
                roses.firstOrNull { it.id == intent.getStringExtra(EXTRA_ROSE) }?.let { rose ->
                    val text = loc.string("notif_rose_change").replace("%@", loc.roseMysteryFullTitle(rose.mystery()))
                    if (roses.size > 1) "${loc.roseName(rose, roses)}: $text" else text
                }
            }
            Kind.ANGELUS -> loc.string(if (Liturgy.isEasterSeason(LocalDate.now())) "notif_regina_body" else "notif_angelus_body")
                .takeIf { prefs.getBoolean(ReminderKeys.ANGELUS_ON, false) }
            Kind.SAINT -> saintText(context, loc, prefs)?.first?.takeIf { prefs.getBoolean(ReminderKeys.SAINT_ON, false) }
            null -> null
        }
        // Tapping the Angelus reminder opens the prayer itself; the saint – the card or the collection
        val route = when (kind) {
            Kind.ANGELUS -> Routes.ANGELUS
            Kind.SAINT -> saintText(context, loc, prefs)?.second
            else -> null
        }
        if (text != null && notificationsAllowed(context)) show(context, kind!!.requestCode, text, route)
        rescheduleAll(context)
    }

    /**
     * Who is remembered today and – while the card is still missing – that a prayer today brings it;
     * with the screen to open (the card when it is the only one and already collected)
     */
    private fun saintText(context: Context, loc: Localizer, prefs: SharedPreferences): Pair<String, String>? {
        val saints = CardCollection.saintsRemembered(context, LocalDate.now())
        if (saints.isEmpty()) return null
        val collected = prefs.getStringSet(ReminderKeys.COLLECTED_SAINTS, emptySet()).orEmpty()
        val missing = saints.filter { it.id !in collected }
        val names = saints.joinToString(" · ") { it.name(loc.language) }
        val text = "${loc.string("notif_saint_title")}: " + if (missing.isEmpty()) names else "$names\n${loc.string("notif_saint_missing")}"
        val route = if (missing.isEmpty() && saints.size == 1) Routes.cardWithAlbum(saints[0]) else Routes.COLLECTION
        return text to route
    }

    private fun sessionName(loc: Localizer, prefs: SharedPreferences, id: String): String {
        val roses = roses(prefs)
        val rose = SessionInfo.roseId(id)?.let { roseId -> roses.firstOrNull { it.id == roseId } }
        return rose?.let { loc.roseName(it, roses) } ?: loc.sessionTitle(id)
    }

    private fun show(context: Context, id: Int, text: String, route: String?) {
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(NotificationChannel(CHANNEL_ID, "Pray", NotificationManager.IMPORTANCE_DEFAULT))
        val intent = Intent(context, MainActivity::class.java).apply {
            putExtra(EXTRA_ROUTE, route)
            // The open app gets the route in onNewIntent instead of a second copy of itself
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val open = PendingIntent.getActivity(context, id, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notification)
            // The app name as the title, so it is clear where the notification comes from
            .setContentTitle("Pray")
            .setContentText(text)
            .setStyle(NotificationCompat.BigTextStyle().bigText(text))
            .setContentIntent(open)
            .setAutoCancel(true)
            .build()
        manager.notify(id, notification)
    }

    // MARK: Helpers

    private fun time(prefs: SharedPreferences, key: String, default: Int): LocalTime =
        LocalTime.ofSecondOfDay(prefs.getInt(key, default).toLong().coerceIn(0, 86_399))

    private fun dayOf(millis: Long) = java.time.Instant.ofEpochMilli(millis).atZone(ZoneId.systemDefault()).toLocalDate()

    private val json = Json { ignoreUnknownKeys = true }

    private fun roses(prefs: SharedPreferences): List<RoseMembership> =
        prefs.getString(RoseMembership.LIST_KEY, null)
            ?.let { runCatching { json.decodeFromString<List<RoseMembership>>(it) }.getOrNull() }.orEmpty()
}

/** Shows a reminder when its alarm goes off */
class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = Reminders.fire(context, intent)
}

/** Alarms are cleared when the phone restarts or the time changes – they are set again */
class RescheduleReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = Reminders.rescheduleAll(context)
}
