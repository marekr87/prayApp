package marekr.pray.wear

import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import androidx.wear.watchface.complications.data.ComplicationData
import androidx.wear.watchface.complications.data.ComplicationType
import androidx.wear.watchface.complications.data.LongTextComplicationData
import androidx.wear.watchface.complications.data.PlainComplicationText
import androidx.wear.watchface.complications.data.ShortTextComplicationData
import androidx.wear.watchface.complications.datasource.ComplicationDataSourceUpdateRequester
import androidx.wear.watchface.complications.datasource.ComplicationRequest
import androidx.wear.watchface.complications.datasource.SuspendingComplicationDataSourceService
import java.time.LocalDate

/**
 * The complication: the mysteries of the day and the prayer streak on the watch face
 * (as on the Apple Watch). Tapping it opens the app.
 */
class PrayComplicationService : SuspendingComplicationDataSourceService() {

    override fun getPreviewData(type: ComplicationType): ComplicationData? = data(type, "Luminous Mysteries", 7, null)

    override suspend fun onComplicationRequest(request: ComplicationRequest): ComplicationData? {
        WatchSession.load(this)
        val snapshot = WatchSession.snapshot
        val today = LocalDate.now().toEpochDay()
        val set = snapshot?.days?.get(today)
        val name = set?.let { snapshot.mysteryNames[it] } ?: return data(request.complicationType, "Pray", 0, tap())
        return data(request.complicationType, name, snapshot.streak(today), tap(), snapshot.word("streak", ""),
            shortName(name, snapshot.mysteryNames.values))
    }

    private fun tap(): PendingIntent = PendingIntent.getActivity(this, 0, Intent(this, WatchActivity::class.java),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)

    /** "Luminous" of "Luminous Mysteries", "Światła" of "Tajemnice Światła" – the word the four names do not share */
    private fun shortName(name: String, all: Collection<String>): String {
        val shared = all.map { it.split(" ").toSet() }.reduceOrNull { a, b -> a intersect b }.orEmpty()
        return name.split(" ").firstOrNull { it !in shared } ?: name
    }

    private fun data(type: ComplicationType, mysteries: String, streak: Int, tap: PendingIntent?, streakWord: String = "",
                     short: String = mysteries): ComplicationData? {
        val description = PlainComplicationText.Builder(if (streak > 0) "$mysteries · $streakWord $streak" else mysteries).build()
        return when (type) {
            // Small: the streak (or the first word of the mysteries), with the mysteries as the title
            ComplicationType.SHORT_TEXT -> ShortTextComplicationData.Builder(
                PlainComplicationText.Builder(if (streak > 0) "🔥$streak" else "✝").build(), description,
            ).setTitle(PlainComplicationText.Builder(short).build()).setTapAction(tap).build()
            ComplicationType.LONG_TEXT -> LongTextComplicationData.Builder(
                PlainComplicationText.Builder(mysteries).build(), description,
            ).setTitle(PlainComplicationText.Builder(if (streak > 0) "🔥 $streak" else "Pray").build()).setTapAction(tap).build()
            else -> null
        }
    }

    companion object {
        /** New data from the phone – the watch face shows it at once */
        fun refresh(context: Context) {
            ComplicationDataSourceUpdateRequester.create(context, ComponentName(context, PrayComplicationService::class.java))
                .requestUpdateAll()
        }
    }
}
