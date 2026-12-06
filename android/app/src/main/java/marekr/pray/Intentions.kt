package marekr.pray

import android.content.SharedPreferences
import androidx.core.content.edit
import kotlinx.serialization.Serializable
import java.util.UUID

/** An intention the user prays for, in their own words. Answered intentions are kept with the date. */
@Serializable
data class PrayerIntention(
    val id: String = UUID.randomUUID().toString(),
    val text: String,
    /** Epoch milliseconds */
    val created: Long = System.currentTimeMillis(),
    /** When the user marked it as answered; null – still being prayed for */
    val answered: Long? = null,
    /** The last change */
    val modified: Long? = null,
) {
    companion object {
        const val STORAGE_KEY = "intentions"
    }
}

/** The intention chosen for the prayer that is open, kept like its progress until the prayer is finished */
class IntentionChoice(private val prefs: SharedPreferences) {
    private fun key(sessionId: String) = "intention.$sessionId"

    fun chosen(sessionId: String): String? = prefs.getString(key(sessionId), null)

    fun choose(id: String?, sessionId: String) = prefs.edit {
        if (id != null) putString(key(sessionId), id) else remove(key(sessionId))
    }

    fun clear(sessionId: String) = prefs.edit { remove(key(sessionId)) }

    /** A deleted intention is no longer chosen in any prayer */
    fun forgetEverywhere(id: String) = prefs.edit {
        prefs.all.filter { (key, value) -> key.startsWith("intention.") && value == id }.keys.forEach { remove(it) }
    }
}
