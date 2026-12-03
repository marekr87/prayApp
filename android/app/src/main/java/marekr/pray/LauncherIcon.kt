package marekr.pray

import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager

/**
 * The Home Screen icon follows the theme, like the alternate icons on iOS. Each icon is an
 * activity alias in the manifest; exactly one of them is enabled.
 *
 * Launchers (e.g. Pixel) keep the icon they loaded and do not switch it with dark mode, so with
 * the System theme the app picks the light or dark icon itself, each time it goes to the background.
 */
object LauncherIcon {
    /** The alias enabled in the manifest – the light icon (with a dark variant for launchers that use it) */
    private const val DEFAULT = ".LauncherSystem"
    private const val LIGHT = ".LauncherLight"
    private const val DARK = ".LauncherDark"
    private val ALL = listOf(DEFAULT, LIGHT, DARK)

    private fun alias(appearance: AppAppearance, systemDark: Boolean): String = when (appearance) {
        AppAppearance.SYSTEM -> if (systemDark) DARK else DEFAULT
        AppAppearance.LIGHT -> LIGHT
        AppAppearance.DARK -> DARK
    }

    /** Enables the icon of the theme and disables the others; does nothing when it is already set */
    fun apply(context: Context, appearance: AppAppearance, systemDark: Boolean) {
        val pm = context.packageManager
        val wanted = alias(appearance, systemDark)
        // The wanted icon first, so there is always an enabled one on the Home Screen
        for (name in listOf(wanted) + ALL.filter { it != wanted }) {
            val component = ComponentName(context, context.packageName + name)
            // "Default" means as in the manifest: only the default alias is enabled there
            val enabled = when (pm.getComponentEnabledSetting(component)) {
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED -> true
                PackageManager.COMPONENT_ENABLED_STATE_DEFAULT -> name == DEFAULT
                else -> false
            }
            if (enabled != (name == wanted)) {
                val state = if (name == wanted) PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                else PackageManager.COMPONENT_ENABLED_STATE_DISABLED
                pm.setComponentEnabledSetting(component, state, PackageManager.DONT_KILL_APP)
            }
        }
    }
}
