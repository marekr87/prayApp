package marekr.pray.ui

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.vector.path
import androidx.compose.ui.unit.dp
import androidx.compose.ui.graphics.Color
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.Filter5
import androidx.compose.material.icons.filled.HourglassBottom
import androidx.compose.material.icons.filled.LocalFlorist
import androidx.compose.material.icons.filled.NotificationsActive
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.filled.Stars
import androidx.compose.material.icons.filled.VolunteerActivism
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
    /** A Latin cross (the Way of the Cross, Lent) – Material has none */
    val latinCross: ImageVector by lazy {
        ImageVector.Builder("LatinCross", 24.dp, 24.dp, 24f, 24f).path(fill = SolidColor(Color.Black)) {
            moveTo(10.5f, 2f); lineTo(13.5f, 2f); lineTo(13.5f, 7f); lineTo(18.5f, 7f); lineTo(18.5f, 10f)
            lineTo(13.5f, 10f); lineTo(13.5f, 22f); lineTo(10.5f, 22f); lineTo(10.5f, 10f); lineTo(5.5f, 10f)
            lineTo(5.5f, 7f); lineTo(10.5f, 7f); close()
        }.build()
    }

    val rosary = Icons.Filled.Workspaces
    val additions = Icons.Filled.FormatQuote
    val chaplet = Icons.Filled.WaterDrop
    val pompeian = Icons.Filled.CalendarMonth
    val rose = Icons.Filled.FilterVintage

    /** The icon of a prayer from the log */
    fun session(id: String): ImageVector = when {
        id == "angelus" || id == "regina" -> Icons.Filled.Notifications
        id == marekr.pray.WayOfTheCross.SESSION_ID -> latinCross
        id.startsWith(marekr.pray.Litany.ID_PREFIX) -> Icons.Filled.Stars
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
        "bell" -> Icons.Filled.Notifications
        "bell_badge" -> Icons.Filled.NotificationsActive
        "flower_may" -> Icons.Filled.LocalFlorist
        "five" -> Icons.Filled.Filter5
        "heart" -> Icons.Filled.Favorite
        "star" -> Icons.Filled.Star
        "intention" -> Icons.Filled.VolunteerActivism
        "litany" -> Icons.Filled.Stars
        "cross" -> latinCross
        "hourglass" -> Icons.Filled.HourglassBottom
        "challenge_advent" -> Icons.Filled.LocalFireDepartment
        "challenge_lent" -> latinCross
        "challenge_may" -> Icons.Filled.LocalFlorist
        "challenge_october" -> rosary
        else -> Icons.Filled.AutoAwesome
    }
}
