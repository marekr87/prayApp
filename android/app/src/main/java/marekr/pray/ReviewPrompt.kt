package marekr.pray

import android.app.Activity
import android.content.SharedPreferences
import androidx.core.content.edit
import com.google.android.play.core.review.ReviewManagerFactory

// MARK: - Asking for a rating

/**
 * When to ask for a rating on Google Play: only someone who has been praying with the app for a
 * while and is in a streak, right after a finished prayer, never twice in one version and at most
 * every four months (as on iOS). Google Play limits how often the window really appears anyway.
 */
object ReviewPrompt {
    const val MINIMUM_PRAYER_DAYS = 7
    const val MINIMUM_STREAK = 3
    const val DAYS_BETWEEN_REQUESTS = 120

    private const val VERSION_KEY = "reviewRequestVersion"
    private const val DATE_KEY = "reviewRequestDate"

    fun shouldAsk(prayerDays: Int, streak: Int, version: String, lastVersion: String?, lastDate: Long?,
                  now: Long = System.currentTimeMillis()): Boolean {
        if (prayerDays < MINIMUM_PRAYER_DAYS || streak < MINIMUM_STREAK || lastVersion == version) return false
        lastDate ?: return true
        return now - lastDate >= DAYS_BETWEEN_REQUESTS * 86_400_000L
    }

    /** Whether to ask now, with what this device remembers about earlier requests */
    fun shouldAsk(prefs: SharedPreferences, prayerDays: Int, streak: Int): Boolean =
        shouldAsk(prayerDays, streak, BuildConfig.VERSION_NAME, prefs.getString(VERSION_KEY, null),
            prefs.getLong(DATE_KEY, -1).takeIf { it >= 0 })

    /** Shows the Google Play rating window and remembers that it was asked */
    fun ask(activity: Activity, prefs: SharedPreferences) {
        prefs.edit {
            putString(VERSION_KEY, BuildConfig.VERSION_NAME)
            putLong(DATE_KEY, System.currentTimeMillis())
        }
        val manager = ReviewManagerFactory.create(activity)
        manager.requestReviewFlow().addOnCompleteListener { request ->
            if (request.isSuccessful) manager.launchReviewFlow(activity, request.result)
        }
    }
}
