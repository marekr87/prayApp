package marekr.pray

import android.content.Context
import android.os.Handler
import android.os.Looper
import androidx.compose.ui.graphics.toArgb
import com.google.android.gms.wearable.Asset
import com.google.android.gms.wearable.DataEvent
import com.google.android.gms.wearable.DataEventBuffer
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable
import com.google.android.gms.wearable.WearableListenerService
import marekr.pray.wear.FinishedPrayer
import marekr.pray.wear.WearSnapshot
import java.time.LocalDate

// MARK: - Building the data

/** The prayers of the phone for the watch: the same sessions the phone shows, in its languages (as on iOS) */
object WearSnapshots {
    fun make(context: Context, loc: Localizer, app: AppState, today: LocalDate = LocalDate.now()): WearSnapshot {
        val prefs = Reminders.prefs(context)
        val additions = RosaryAdditions(context, prefs)
        val builder = Builder(loc, today.toEpochDay())
        val todaySet = MysterySet.forDay(today)
        val daySubtitle = "${loc.title("text_day_mysteries")}: ${loc.string(todaySet.titleKey)}"
        val sections = mutableListOf<WearSnapshot.Section>()

        // The same cards as in "Prayers" on the phone
        val rosaries = MysterySet.entries.map { builder.add(Sessions.rosary(it), icon = it.rawValue) }
        sections += WearSnapshot.Section("rosary", loc.title("text_rosary"), daySubtitle, "rosary", todaySet.tint.toArgb(), rosaries)

        val withAdditions = MysterySet.entries.map {
            builder.add(Sessions.rosaryWithAdditions(it, additions.mode, additions.form), icon = it.rawValue, additions = additions)
        }
        sections += WearSnapshot.Section("additions", loc.title("text_rosary_additions"), daySubtitle, "additions",
            RosaryAdditions.TINT.toArgb(), withAdditions)

        val chaplet = builder.add(Sessions.chaplet(loc.language(LanguageDomain.CHAPLET), loc), icon = "chaplet")
        sections += WearSnapshot.Section("chaplet", loc.title("text_chaplet"), null, "chaplet", SessionInfo.CHAPLET_TINT.toArgb(), listOf(chaplet))

        val novena = app.pompeian
        if (!novena.isFinished) {
            val parts = MysterySet.pompeianParts.map { builder.add(Sessions.pompeianPart(it), icon = it.rawValue) }
            val phase = loc.string(if (novena.isPetition) "ui_petition" else "ui_thanksgiving")
            sections += WearSnapshot.Section("pompeian", loc.title("text_pompeian"),
                "${loc.string("ui_day")} ${novena.displayDay} / ${PompeianProgress.TOTAL_DAYS} · $phase", "pompeian",
                SessionInfo.POMPEIAN_TINT.toArgb(), parts, novena.done.map { "pompeian.$it" })
        }

        if (app.roses.isNotEmpty()) {
            val roses = app.roses.map { rose ->
                builder.add(Sessions.rose(rose, today), icon = "rose", title = loc.roseName(rose, app.roses),
                    subtitle = loc.roseMysteryFullTitle(rose.mystery(today)))
            }
            sections += WearSnapshot.Section("rose", loc.title("text_rose"),
                if (app.roses.size == 1) loc.roseMysteryFullTitle(app.roses[0].mystery(today)) else null,
                "rose", SessionInfo.ROSE_TINT.toArgb(), roses)
        }

        val angelus = builder.add(Sessions.angelus(context, loc, today), icon = "angelus")
        sections += WearSnapshot.Section("angelus",
            loc.title(if (Liturgy.isEasterSeason(today)) "text_regina_caeli" else "ui_angelus_reminder"), null, "angelus",
            ANGELUS_TINT.toArgb(), listOf(angelus))

        val words = mapOf(
            "dayMysteries" to loc.title("text_day_mysteries"),
            "finished" to loc.string("ui_completed"),
            "finish" to loc.string("ui_finish"),
            "back" to loc.string("ui_back"),
            "next" to loc.string("ui_next"),
            "done" to loc.string("ui_done"),
            "streak" to loc.string("ui_streak"),
            "close" to loc.string("ui_cancel"),
        )
        val run = app.latestRun
        return WearSnapshot(
            days = (0L..7L).associate { today.toEpochDay() + it to MysterySet.forDay(today.plusDays(it)).rawValue },
            sections = sections,
            prayers = builder.prayers,
            texts = builder.texts,
            words = words,
            textScale = prefs.getFloat(AccessibilityKeys.TEXT_SCALE, 1f),
            boldText = prefs.getBoolean(AccessibilityKeys.BOLD_TEXT, false),
            streakLastDay = run?.lastDay?.toEpochDay(),
            streakLength = run?.length,
            streakGraceDay = run?.graceDay?.toEpochDay(),
            mysteryNames = MysterySet.entries.associate { it.rawValue to loc.string(it.titleKey) },
        )
    }

    /** Turns sessions into prayers for the watch, each text kept once */
    private class Builder(val loc: Localizer, val seed: Long) {
        val prayers = mutableListOf<WearSnapshot.Prayer>()
        val texts = mutableListOf<String>()
        private val textIndex = mutableMapOf<String, Int>()

        private fun text(value: String): Int = textIndex.getOrPut(value) { texts += value; texts.lastIndex }

        /** Adds a session and returns its id */
        fun add(session: PrayerSession, icon: String, title: String? = null, subtitle: String? = null,
                additions: RosaryAdditions? = null): String {
            fun content(key: String) = loc.string(key, session.domain)
            val set = session.mysterySet
            val steps = session.steps.map { step ->
                // The same words as the phone's header and card
                var heading: String? = null
                var fruit: String? = null
                step.decade?.let { decade ->
                    if (set != null) {
                        heading = "$decade. ${content(set.mysteryKey(decade))}"
                        if (step.isAnnouncement) fruit = "${content("ui_fruit")}: ${content(set.fruitKey(decade))}"
                    } else {
                        heading = "$decade / 5"
                    }
                }
                var badge: String? = if (step.isOptional) loc.string("ui_optional") else null
                if (step.isAnnouncement && step.decade != null && set != null && !SessionInfo.isRose(session.id)) {
                    badge = "${step.decade} / 5"
                }
                // The rosary with additions: for faith, hope and love at the beginning
                step.additionKey?.takeIf { RosaryAdditions.isIntro(it) }?.let { badge = loc.string("ui_additions_intro_${step.beadFilled}") }
                // The Hail Mary with its addition, as one text
                var body = loc.stepBody(step, session)
                additions?.addition(step, session, loc, seed)?.let {
                    body = RosaryAdditions.compose(body, it, loc.language(session.domain), includesRest(step, session))
                }
                WearSnapshot.Step(content(step.titleKey), text(body), heading, badge, fruit, step.beadTotal, step.beadFilled,
                    step.isAnnouncement)
            }
            prayers += WearSnapshot.Prayer(session.id, title ?: loc.title(session.titleKey),
                subtitle ?: set?.let { content(it.titleKey) }, icon, session.tint.toArgb(), steps)
            return session.id
        }
    }
}

// MARK: - Connection to the watch

/**
 * Sends the watch the prayers (Wearable Data Layer – the watch gets the latest even when it is away
 * now) and records the prayers finished on the watch in the history.
 */
object WearBridge {
    private var lastSent: Int? = null

    /** Sends new prayers to the watch, only when they changed */
    fun update(context: Context, loc: Localizer, app: AppState) {
        val bytes = runCatching { WearSnapshot.encode(WearSnapshots.make(context, loc, app)) }.getOrNull() ?: return
        // Debug builds keep a copy, so the watch app can be tried in an emulator without pairing
        if (BuildConfig.DEBUG) runCatching { java.io.File(context.filesDir, "wear_snapshot.bin").writeBytes(bytes) }
        val hash = bytes.contentHashCode()
        if (hash == lastSent) return
        val request = PutDataMapRequest.create(WearSnapshot.PRAYERS_PATH).apply {
            dataMap.putAsset(WearSnapshot.PRAYERS_ASSET, Asset.createFromBytes(bytes))
        }.asPutDataRequest().setUrgent()
        Wearable.getDataClient(context).putDataItem(request).addOnSuccessListener { lastSent = hash }
    }
}

/** Prayers finished on the watch arrive here, also when the app is closed */
class PhoneWearService : WearableListenerService() {
    override fun onDataChanged(events: DataEventBuffer) {
        val finished = events.filter { it.type == DataEvent.TYPE_CHANGED && it.dataItem.uri.path.orEmpty().startsWith(WearSnapshot.FINISHED_PREFIX) }
            .mapNotNull { event -> event.dataItem.data?.let { FinishedPrayer.decode(it) }?.let { it to event.dataItem.uri } }
        if (finished.isEmpty()) return
        val context = applicationContext
        // The app state is Compose state – changed on the main thread
        Handler(Looper.getMainLooper()).post {
            val app = AppHolder.state(context)
            finished.forEach { (prayer, _) -> app.finishFromWatch(prayer.id, prayer.started, prayer.finished) }
            // The novena day or a rose may have changed – the watch gets the new state
            WearBridge.update(context, Localizer(context, Reminders.prefs(context)), app)
        }
        // Each prayer is recorded once (the phone also ignores a repeated one)
        finished.forEach { (_, uri) -> Wearable.getDataClient(context).deleteDataItems(uri) }
    }
}
