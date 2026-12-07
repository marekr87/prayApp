package marekr.pray.widget

import android.content.Context
import android.content.Intent
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.ColorFilter
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.Image
import androidx.glance.ImageProvider
import androidx.glance.LocalSize
import androidx.glance.action.Action
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.GlanceAppWidgetReceiver
import androidx.glance.appwidget.LinearProgressIndicator
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.action.actionStartActivity
import androidx.glance.appwidget.cornerRadius
import androidx.glance.appwidget.provideContent
import androidx.glance.appwidget.updateAll
import androidx.glance.background
import androidx.glance.layout.Alignment
import androidx.glance.layout.Column
import androidx.glance.layout.Row
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.layout.size
import androidx.glance.layout.width
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextStyle
import androidx.glance.unit.ColorProvider
import kotlinx.serialization.json.Json
import marekr.pray.AppAppearance
import marekr.pray.AppPalette
import marekr.pray.LanguageDomain
import marekr.pray.Localizer
import marekr.pray.MainActivity
import marekr.pray.MysterySet
import marekr.pray.PompeianProgress
import marekr.pray.PrayerLog
import marekr.pray.PrayerLogEntry
import marekr.pray.R
import marekr.pray.Reminders
import marekr.pray.Routes
import java.time.LocalDate

/**
 * "Today's prayer" on the home screen – the same as the iOS widget: the mysteries of the day,
 * the day streak and the Pompeian novena (or all days of prayer), in the app's language and look.
 */
class TodayWidget : GlanceAppWidget() {
    override val sizeMode = SizeMode.Responsive(setOf(SMALL, MEDIUM))

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val data = TodayData.load(context)
        provideContent { Content(context, data) }
    }

    companion object {
        val SMALL = DpSize(150.dp, 150.dp)
        val MEDIUM = DpSize(300.dp, 150.dp)

        /** Called by the app when something the widget shows has changed */
        suspend fun refresh(context: Context) = runCatching { TodayWidget().updateAll(context) }
    }
}

class TodayWidgetReceiver : GlanceAppWidgetReceiver() {
    override val glanceAppWidget: GlanceAppWidget = TodayWidget()
}

/** What the widget shows, worked out from the app's data */
data class TodayData(
    val set: MysterySet,
    val dayMysteriesTitle: String,
    val mysteries: String,
    val streakTitle: String,
    val streak: Int,
    val prayedToday: Boolean,
    val prayerDaysTitle: String,
    val prayerDays: Int,
    val pompeianTitle: String,
    /** "Day 12 / 54" while a novena is in progress */
    val novena: String?,
    val novenaFraction: Float,
    val dark: Boolean,
    val palette: AppPalette,
) {
    companion object {
        private val json = Json { ignoreUnknownKeys = true }

        fun load(context: Context): TodayData {
            val prefs = Reminders.prefs(context)
            val loc = Localizer(context, prefs)
            val set = MysterySet.forDay()
            val log = prefs.getString("prayerLog", null)
                ?.let { runCatching { json.decodeFromString<List<PrayerLogEntry>>(it) }.getOrNull() }.orEmpty()
            val days = PrayerLog.prayerDays(log)
            val novena = prefs.getString("pompeian", null)
                ?.let { runCatching { json.decodeFromString<PompeianProgress>(it) }.getOrNull() } ?: PompeianProgress()
            val started = novena.day > 1 || novena.done.isNotEmpty()
            val appearance = AppAppearance.entries.firstOrNull { it.rawValue == prefs.getString("appearance", null) } ?: AppAppearance.SYSTEM
            val systemDark = (context.resources.configuration.uiMode and android.content.res.Configuration.UI_MODE_NIGHT_MASK) ==
                android.content.res.Configuration.UI_MODE_NIGHT_YES
            return TodayData(
                set = set,
                dayMysteriesTitle = loc.title("text_day_mysteries"),
                mysteries = loc.string(set.titleKey),
                streakTitle = loc.string("ui_streak"),
                streak = PrayerLog.streak(days),
                prayedToday = LocalDate.now() in days,
                prayerDaysTitle = loc.string("ui_prayer_days"),
                prayerDays = days.size,
                pompeianTitle = loc.title("text_pompeian"),
                novena = if (started && !novena.isFinished) "${loc.string("ui_day")} ${novena.day} / ${PompeianProgress.TOTAL_DAYS}" else null,
                novenaFraction = novena.fraction,
                dark = when (appearance) { AppAppearance.DARK -> true; AppAppearance.LIGHT -> false; else -> systemDark },
                palette = AppPalette.entries.firstOrNull { it.rawValue == prefs.getString("palette", null) } ?: AppPalette.COLOR,
            )
        }
    }
}

// MARK: - Look

private fun icon(set: MysterySet) = when (set) {
    MysterySet.JOYFULL -> R.drawable.widget_joyful
    MysterySet.LUMINOUS -> R.drawable.widget_luminous
    MysterySet.SORROWFUL -> R.drawable.widget_sorrowful
    MysterySet.GLORIOUS -> R.drawable.widget_glorious
}

/** Opens a screen of the app (the same routes as the notifications) */
private fun open(context: Context, route: String): Action = actionStartActivity(
    Intent(context, MainActivity::class.java).apply {
        putExtra(Reminders.EXTRA_ROUTE, route)
        flags = Intent.FLAG_ACTIVITY_SINGLE_TOP
        // Each link its own intent
        data = android.net.Uri.parse("pray://widget/$route")
    }
)

private class Colors(data: TodayData) {
    /** The color of the mysteries, gray or sand with those palettes – as in the app */
    val tint: Color = when (data.palette) {
        AppPalette.COLOR -> data.set.tint
        AppPalette.GRAYSCALE -> Color(0.55f, 0.55f, 0.55f)
        AppPalette.SAND -> Color(0.72f, 0.58f, 0.40f)
    }
    val base: Color = when {
        data.palette == AppPalette.SAND && data.dark -> Color(0.13f, 0.09f, 0.05f)
        data.palette == AppPalette.SAND -> Color(1f, 0.96f, 0.88f)
        data.dark -> Color(0.09f, 0.09f, 0.10f)
        else -> Color(0.98f, 0.98f, 0.99f)
    }
    val background: Color = lerp(base, tint, if (data.dark) 0.28f else 0.16f)
    val text: Color = if (data.dark) Color.White else Color(0.08f, 0.08f, 0.10f)
    val secondary: Color = text.copy(alpha = 0.65f)
    val icon: Color = if (data.palette == AppPalette.COLOR) tint else text
    val flame: Color = if (data.palette == AppPalette.COLOR) Color(1f, 0.58f, 0.0f) else text
}

@Composable
private fun Content(context: Context, data: TodayData) {
    val c = Colors(data)
    val medium = LocalSize.current.width >= 250.dp
    Row(
        GlanceModifier.fillMaxSize().background(c.background).cornerRadius(24.dp).padding(16.dp)
            .clickable(open(context, Routes.rosary(data.set))),
    ) {
        Mysteries(data, c, GlanceModifier.defaultWeight())
        if (medium) {
            Spacer(GlanceModifier.width(16.dp))
            Column(GlanceModifier.defaultWeight()) {
                Column(GlanceModifier.clickable(open(context, Routes.HISTORY))) {
                    Text(data.streakTitle, style = TextStyle(color = ColorProvider(c.secondary), fontSize = 12.sp), maxLines = 1)
                    Streak(data, c)
                }
                Spacer(GlanceModifier.height(12.dp))
                if (data.novena != null) {
                    Column(GlanceModifier.clickable(open(context, Routes.POMPEIAN))) {
                        Text(data.pompeianTitle, style = TextStyle(color = ColorProvider(c.secondary), fontSize = 12.sp), maxLines = 1)
                        Text(data.novena, style = TextStyle(color = ColorProvider(c.text), fontSize = 15.sp, fontWeight = FontWeight.Medium))
                        Spacer(GlanceModifier.height(4.dp))
                        LinearProgressIndicator(progress = data.novenaFraction, color = ColorProvider(Color(0.88f, 0.45f, 0.64f)),
                            backgroundColor = ColorProvider(c.secondary.copy(alpha = 0.25f)))
                    }
                } else {
                    // Without a novena in progress: all days of prayer, like in the history
                    Column(GlanceModifier.clickable(open(context, Routes.HISTORY))) {
                        Text(data.prayerDaysTitle, style = TextStyle(color = ColorProvider(c.secondary), fontSize = 12.sp), maxLines = 1)
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Image(ImageProvider(R.drawable.widget_calendar), null, GlanceModifier.size(16.dp), colorFilter = ColorFilter.tint(ColorProvider(c.text)))
                            Text(" ${data.prayerDays}", style = TextStyle(color = ColorProvider(c.text), fontSize = 15.sp, fontWeight = FontWeight.Medium))
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun Mysteries(data: TodayData, c: Colors, modifier: GlanceModifier) {
    Column(modifier.fillMaxSize()) {
        Image(ImageProvider(icon(data.set)), null, GlanceModifier.size(28.dp), colorFilter = ColorFilter.tint(ColorProvider(c.icon)))
        Spacer(GlanceModifier.defaultWeight())
        Text(data.dayMysteriesTitle, style = TextStyle(color = ColorProvider(c.secondary), fontSize = 12.sp), maxLines = 1)
        Text(data.mysteries, style = TextStyle(color = ColorProvider(c.text), fontSize = 16.sp, fontWeight = FontWeight.Bold), maxLines = 2)
        if (LocalSize.current.width < 250.dp) {
            Spacer(GlanceModifier.height(6.dp))
            Streak(data, c)
        }
    }
}

@Composable
private fun Streak(data: TodayData, c: Colors) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Image(ImageProvider(R.drawable.widget_flame), data.streakTitle, GlanceModifier.size(16.dp),
            colorFilter = ColorFilter.tint(ColorProvider(if (data.prayedToday) c.flame else c.secondary)))
        Text(" ${data.streak}", style = TextStyle(color = ColorProvider(if (data.prayedToday) c.flame else c.secondary),
            fontSize = 15.sp, fontWeight = FontWeight.Medium))
    }
}
