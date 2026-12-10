package marekr.pray

import android.content.SharedPreferences
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.content.edit

/** Light, dark or following the system setting */
enum class AppAppearance(val rawValue: String) {
    SYSTEM("system"), LIGHT("light"), DARK("dark");

    val titleKey: String get() = "ui_appearance_$rawValue"
}

/**
 * Colors of the app, independent of light/dark: full color, shades of gray or shades of sand
 * (browns and creams). An unknown stored value falls back to full color.
 */
enum class AppPalette(val rawValue: String) {
    COLOR("color"), GRAYSCALE("grayscale"), SAND("sand");

    val titleKey: String get() = "ui_palette_$rawValue"
    val removesColor: Boolean get() = this != COLOR
}

/**
 * Typeface of the whole app. Android has no rounded, condensed or expanded system variants,
 * so those iOS choices are left out (a stored value of theirs falls back to the system font).
 */
enum class AppFont(val rawValue: String) {
    SYSTEM("system"), SERIF("serif"), MONOSPACED("monospaced");

    val titleKey: String get() = "ui_font_$rawValue"
}

/** Notification settings – the same keys as on iOS */
object ReminderKeys {
    const val DAILY_ON = "notifyDaily"
    /** Seconds since midnight */
    const val DAILY_TIME = "notifyDailyTime"
    const val UNFINISHED_ON = "notifyUnfinished"
    const val UNFINISHED_TIME = "notifyUnfinishedTime"
    const val ROSE_ON = "notifyRose"
    const val ROSE_TIME = "notifyRoseTime"
    const val ANGELUS_ON = "notifyAngelus"
    const val ANGELUS_TIME = "notifyAngelusTime"
    const val SAINT_ON = "notifySaint"
    const val SAINT_TIME = "notifySaintTime"
    /** The saints already in the collection (written by the app state, read when the reminder fires) */
    const val COLLECTED_SAINTS = "collectedSaints"

    const val DEFAULT_DAILY_TIME = 20 * 3600
    const val DEFAULT_UNFINISHED_TIME = 21 * 3600
    const val DEFAULT_ROSE_TIME = 19 * 3600
    /** Noon */
    const val DEFAULT_ANGELUS_TIME = 12 * 3600
    const val DEFAULT_SAINT_TIME = 8 * 3600
}

/** The stored settings as Compose state, so screens redraw when they change */
class Settings(private val prefs: SharedPreferences) {

    var haptics by bool("haptics", true)
    var sounds by bool("sounds", true)
    var appearance by enumValue("appearance", AppAppearance.SYSTEM, AppAppearance.entries) { it.rawValue }
    var palette by enumValue("palette", AppPalette.COLOR, AppPalette.entries) { it.rawValue }
    var font by enumValue("font", AppFont.SYSTEM, AppFont.entries) { it.rawValue }
    /** The Home Screen icon; switched when the app goes to the background (see LauncherIcon) */
    var appIcon by enumValue("appIcon", AppIconChoice.PURPLE, AppIconChoice.entries) { it.rawValue }
    /** The prayer on the Lock Screen (off by default) */
    var lockScreen by bool(PrayerLockScreen.ENABLED_KEY, false)

    var dailyOn by bool(ReminderKeys.DAILY_ON, false)
    var dailyTime by int(ReminderKeys.DAILY_TIME, ReminderKeys.DEFAULT_DAILY_TIME)
    var unfinishedOn by bool(ReminderKeys.UNFINISHED_ON, false)
    var unfinishedTime by int(ReminderKeys.UNFINISHED_TIME, ReminderKeys.DEFAULT_UNFINISHED_TIME)
    var roseOn by bool(ReminderKeys.ROSE_ON, false)
    var roseTime by int(ReminderKeys.ROSE_TIME, ReminderKeys.DEFAULT_ROSE_TIME)
    var textScale by float(AccessibilityKeys.TEXT_SCALE, 1f)
    var readingMode by bool(AccessibilityKeys.READING_MODE, false)
    var boldText by bool(AccessibilityKeys.BOLD_TEXT, false)
    var tapToAdvance by bool(AccessibilityKeys.TAP_TO_ADVANCE, false)
    var speechRate by float(AccessibilityKeys.SPEECH_RATE, 1f)
    var autoRead by bool(AccessibilityKeys.AUTO_READ, false)

    var angelusOn by bool(ReminderKeys.ANGELUS_ON, false)
    var angelusTime by int(ReminderKeys.ANGELUS_TIME, ReminderKeys.DEFAULT_ANGELUS_TIME)
    var saintOn by bool(ReminderKeys.SAINT_ON, false)
    var saintTime by int(ReminderKeys.SAINT_TIME, ReminderKeys.DEFAULT_SAINT_TIME)

    /**
     * Puts every setting back as after installing the app. The prayer history, progress
     * and achievements are data, not settings – they stay.
     */
    fun restoreFactory(loc: Localizer) {
        prefs.edit { FACTORY_KEYS.forEach { remove(it) } }
        haptics = true
        sounds = true
        appearance = AppAppearance.SYSTEM
        palette = AppPalette.COLOR
        font = AppFont.SYSTEM
        appIcon = AppIconChoice.PURPLE
        lockScreen = false
        dailyOn = false
        dailyTime = ReminderKeys.DEFAULT_DAILY_TIME
        unfinishedOn = false
        unfinishedTime = ReminderKeys.DEFAULT_UNFINISHED_TIME
        roseOn = false
        roseTime = ReminderKeys.DEFAULT_ROSE_TIME
        angelusOn = false
        angelusTime = ReminderKeys.DEFAULT_ANGELUS_TIME
        saintOn = false
        saintTime = ReminderKeys.DEFAULT_SAINT_TIME
        textScale = 1f
        readingMode = false
        boldText = false
        tapToAdvance = false
        speechRate = 1f
        autoRead = false
        loc.resetLanguages()
    }

    // MARK: Stored values

    /** A setting kept in the preferences and mirrored in Compose state */
    private inner class Stored<T>(initial: T, private val write: (T) -> Unit) {
        private var state = mutableStateOf(initial)
        operator fun getValue(owner: Any?, property: kotlin.reflect.KProperty<*>): T = state.value
        operator fun setValue(owner: Any?, property: kotlin.reflect.KProperty<*>, value: T) {
            state.value = value
            write(value)
        }
    }

    private fun bool(key: String, default: Boolean) =
        Stored(prefs.getBoolean(key, default)) { prefs.edit { putBoolean(key, it) } }

    private fun float(key: String, default: Float) =
        Stored(prefs.getFloat(key, default)) { prefs.edit { putFloat(key, it) } }

    private fun int(key: String, default: Int) =
        Stored(prefs.getInt(key, default)) { prefs.edit { putInt(key, it) } }

    private fun <T> enumValue(key: String, default: T, all: List<T>, raw: (T) -> String) =
        Stored(all.firstOrNull { raw(it) == prefs.getString(key, null) } ?: default) { prefs.edit { putString(key, raw(it)) } }

    companion object {
        val FACTORY_KEYS = listOf(
            "appearance", "palette", "font", "appIcon", "haptics", "sounds", "lockScreen", "lockScreenText",
            ReminderKeys.DAILY_ON, ReminderKeys.DAILY_TIME, ReminderKeys.UNFINISHED_ON, ReminderKeys.UNFINISHED_TIME,
            ReminderKeys.ROSE_ON, ReminderKeys.ROSE_TIME, ReminderKeys.ANGELUS_ON, ReminderKeys.ANGELUS_TIME,
            ReminderKeys.SAINT_ON, ReminderKeys.SAINT_TIME,
            RosaryAdditions.MODE_KEY, RosaryAdditions.FORM_KEY,
        ) + AccessibilityKeys.ALL
    }
}
