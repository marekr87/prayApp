package marekr.pray.wear

import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.content.edit

/**
 * The prayer open on the watch and the step it is at. The place is kept,
 * so the prayer can be continued after leaving the app.
 */
class PrayerProgress(context: Context) {
    private val app = context.applicationContext
    private val prefs = context.getSharedPreferences("watch", Context.MODE_PRIVATE)

    /** The id of the prayer being prayed; null – choosing */
    var prayerId by mutableStateOf(prefs.getString(ID, null))
        private set
    /** The current step; equal to the number of steps once the prayer is finished */
    var step by mutableIntStateOf(prefs.getInt(STEP, 0))
        private set
    private var started: Long? = prefs.getLong(STARTED, -1).takeIf { it >= 0 }

    fun begin(id: String) {
        prayerId = id
        step = 0
        started = System.currentTimeMillis()
        save()
    }

    /** One step on; returns what happened, so the screen can give the right tap */
    fun advance(prayer: WearSnapshot.Prayer): Move {
        if (step >= prayer.steps.size) return Move.NONE
        step++
        save()
        if (step == prayer.steps.size) {
            WatchSession.sendFinished(app, prayer.id, started, System.currentTimeMillis())
            return Move.FINISHED
        }
        val heading = prayer.steps[step].heading
        return if (heading != null && heading != prayer.steps[step - 1].heading) Move.NEW_DECADE else Move.STEP
    }

    /** One step back (a mistaken tap) */
    fun back() {
        if (step == 0) return
        step--
        save()
    }

    fun close() {
        prayerId = null
        step = 0
        started = null
        prefs.edit { clear() }
    }

    private fun save() = prefs.edit {
        putString(ID, prayerId)
        putInt(STEP, step)
        started?.let { putLong(STARTED, it) }
    }

    enum class Move { NONE, STEP, NEW_DECADE, FINISHED }

    private companion object {
        const val ID = "prayer"
        const val STEP = "step"
        const val STARTED = "started"
    }
}
