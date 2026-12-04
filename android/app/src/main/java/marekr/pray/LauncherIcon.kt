package marekr.pray

import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager

/** The Home Screen icon, chosen in settings – the same choices as on iOS */
enum class AppIconChoice(val rawValue: String, val alias: String) {
    PURPLE("purple", ".LauncherPurple"),
    LIGHT("light", ".LauncherLight"),
    SAND("sand", ".LauncherSand"),
    GRAY("gray", ".LauncherGray");

    val titleKey: String get() = "ui_icon_$rawValue"
}

/**
 * Switches the Home Screen icon. Each icon is an activity alias in the manifest; exactly one of
 * them is enabled. Called when the app goes to the background: disabling the icon the app was
 * opened with closes the app.
 */
object LauncherIcon {
    /** The alias enabled in the manifest */
    private val DEFAULT = AppIconChoice.PURPLE

    /** Enables the chosen icon and disables the others; does nothing when it is already set */
    fun apply(context: Context, choice: AppIconChoice) {
        val pm = context.packageManager
        // The chosen icon first, so there is always an enabled one on the Home Screen
        for (option in listOf(choice) + AppIconChoice.entries.filter { it != choice }) {
            val component = ComponentName(context, context.packageName + option.alias)
            // "Default" means as in the manifest: only the purple icon is enabled there
            val enabled = when (pm.getComponentEnabledSetting(component)) {
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED -> true
                PackageManager.COMPONENT_ENABLED_STATE_DEFAULT -> option == DEFAULT
                else -> false
            }
            if (enabled != (option == choice)) {
                val state = if (option == choice) PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                else PackageManager.COMPONENT_ENABLED_STATE_DISABLED
                pm.setComponentEnabledSetting(component, state, PackageManager.DONT_KILL_APP)
            }
        }
    }
}
