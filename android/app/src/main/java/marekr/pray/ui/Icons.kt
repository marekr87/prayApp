package marekr.pray.ui

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.Bedtime
import androidx.compose.material.icons.filled.CalendarMonth
import androidx.compose.material.icons.filled.Eco
import androidx.compose.material.icons.filled.Notifications
import androidx.compose.material.icons.filled.EventAvailable
import androidx.compose.material.icons.filled.FilterVintage
import androidx.compose.material.icons.filled.FormatQuote
import androidx.compose.material.icons.filled.GridView
import androidx.compose.material.icons.filled.Layers
import androidx.compose.material.icons.filled.LocalFireDepartment
import androidx.compose.material.icons.filled.Looks
import androidx.compose.material.icons.filled.MilitaryTech
import androidx.compose.material.icons.filled.Schedule
import androidx.compose.material.icons.filled.SelfImprovement
import androidx.compose.material.icons.filled.Verified
import androidx.compose.material.icons.filled.WaterDrop
import androidx.compose.material.icons.filled.WbSunny
import androidx.compose.material.icons.filled.WbTwilight
import androidx.compose.material.icons.filled.Workspaces
import androidx.compose.material.icons.outlined.WaterDrop
import androidx.compose.ui.graphics.vector.ImageVector
import marekr.pray.SessionInfo

/** Material counterparts of the SF Symbols used on iOS (SF Symbols may only be used on Apple platforms) */
object PrayIcons {
    val rosary = Icons.Filled.Workspaces
    val additions = Icons.Filled.FormatQuote
    val chaplet = Icons.Filled.WaterDrop
    val pompeian = Icons.Filled.CalendarMonth
    val rose = Icons.Filled.FilterVintage

    /** The icon of a prayer from the log */
    fun session(id: String): ImageVector = when {
        id == "angelus" || id == "regina" -> Icons.Filled.Notifications
        SessionInfo.isRose(id) -> rose
        id == "chaplet" -> chaplet
        else -> SessionInfo.mysterySet(id)?.icon ?: chaplet
    }

    /** The icon of an achievement (names from Achievements.kt) */
    fun achievement(name: String): ImageVector = when (name) {
        "sparkles" -> Icons.Filled.AutoAwesome
        "rosary" -> rosary
        "grid" -> Icons.Filled.GridView
        "sun" -> Icons.Filled.WbSunny
        "leaf" -> Icons.Filled.Eco
        "drop" -> chaplet
        "clock" -> Icons.Filled.Schedule
        "nine" -> Icons.Filled.Looks
        "drop_circle" -> Icons.Outlined.WaterDrop
        "flame" -> Icons.Filled.LocalFireDepartment
        "calendar_check" -> Icons.Filled.EventAvailable
        "hands" -> Icons.Filled.SelfImprovement
        "rosette" -> Icons.Filled.MilitaryTech
        "flower" -> rose
        "cycle" -> Icons.Filled.Verified
        "sunrise" -> Icons.Filled.WbTwilight
        "moon" -> Icons.Filled.Bedtime
        "stack" -> Icons.Filled.Layers
        else -> Icons.Filled.AutoAwesome
    }
}
