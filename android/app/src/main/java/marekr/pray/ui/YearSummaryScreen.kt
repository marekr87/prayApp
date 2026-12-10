package marekr.pray.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.ArrowDropDown
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.BarChart
import androidx.compose.material.icons.filled.Bedtime
import androidx.compose.material.icons.filled.CalendarMonth
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.EventAvailable
import androidx.compose.material.icons.filled.LocalFireDepartment
import androidx.compose.material.icons.filled.Share
import androidx.compose.material.icons.filled.Verified
import androidx.compose.material.icons.filled.WaterDrop
import androidx.compose.material.icons.filled.WbSunny
import androidx.compose.material.icons.filled.WbTwilight
import androidx.compose.material.icons.filled.Workspaces
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch
import marekr.pray.AppLanguage
import marekr.pray.AppState
import marekr.pray.Localizer
import marekr.pray.YearSummary
import marekr.pray.capitalizedFirst
import java.time.Month
import java.time.format.TextStyle
import java.util.Locale

val YEAR_TINT = Color(0.55f, 0.42f, 0.92f)

private val YearSummary.TimeOfDay.icon: ImageVector
    get() = when (this) {
        YearSummary.TimeOfDay.MORNING -> Icons.Filled.WbTwilight
        YearSummary.TimeOfDay.AFTERNOON -> Icons.Filled.WbSunny
        YearSummary.TimeOfDay.EVENING -> Icons.Filled.WbTwilight
        YearSummary.TimeOfDay.NIGHT -> Icons.Filled.Bedtime
    }

/** From December to mid-January: an invitation on the home screen to look back at the year */
@Composable
fun YearSummaryRow(loc: Localizer, onClick: () -> Unit) =
    SummaryRow("${loc.string("ui_year_summary_title")} ${YearSummary.seasonYear()}", loc.string("ui_year_summary_home_hint"), onClick)

/** In the first week of a month: the month before */
@Composable
fun MonthSummaryRow(loc: Localizer, onClick: () -> Unit) {
    val (year, month) = YearSummary.previousMonth()
    SummaryRow("${monthName(loc, month)} $year", loc.string("ui_month_summary_home_hint"), onClick)
}

@Composable
private fun SummaryRow(title: String, hint: String, onClick: () -> Unit) {
    GlassCard(Modifier.fillMaxWidth(), onClick = onClick) {
        Row(Modifier.padding(18.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(52.dp).background(YEAR_TINT.copy(alpha = 0.55f), CircleShape), contentAlignment = Alignment.Center) {
                Icon(Icons.Filled.AutoAwesome, contentDescription = null)
            }
            Column(Modifier.padding(start = 14.dp).weight(1f)) {
                Text(title, style = MaterialTheme.typography.titleMedium)
                Text(hint, style = MaterialTheme.typography.bodySmall, maxLines = 2,
                    color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.75f))
            }
            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null,
                tint = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.6f))
        }
    }
}

@Composable
fun YearSummaryScreen(
    loc: Localizer,
    app: AppState,
    onBack: () -> Unit,
    /** The summary of the month before (from Home in the first week of a month) */
    startsWithPreviousMonth: Boolean = false,
) {
    val start = if (startsWithPreviousMonth) YearSummary.previousMonth() else YearSummary.seasonYear() to null
    var year by rememberSaveable { mutableIntStateOf(start.first) }
    /** null – the whole year */
    var month by rememberSaveable { mutableStateOf(start.second) }
    val summary = remember(year, month, app.log, app.intentions) { YearSummary.make(year, app.log, app.intentions, month = month) }
    val years = (YearSummary.years(app.log) + year).toSet().sortedDescending()
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    // The share image: the number of prayers, rosaries and days of prayer
    val title = month?.let { "${monthName(loc, it)} $year" } ?: "${loc.string("ui_year_summary_title")} $year"
    val lines = buildList {
        add("${summary.prayers} · ${loc.string("ui_year_prayers")}")
        if (summary.rosaries > 0) add("${summary.rosaries} · ${loc.string("ui_year_rosaries")}")
        add("${summary.prayerDays} · ${loc.string("ui_prayer_days")}")
    }
    val card = rememberShareCardLayer { ShareCard(Icons.Filled.AutoAwesome, YEAR_TINT, title, lines.joinToString("\n"), "Pray") }
    // "Label: number" – no plural forms to get wrong in any language
    val shareText = "$title – ${loc.string("ui_year_prayers")}: ${summary.prayers}, ${loc.string("ui_prayer_days")}: ${summary.prayerDays}"

    TintedScreen(YEAR_TINT, onBack, actions = {
        if (!summary.isEmpty) {
            IconButton(onClick = { scope.launch { shareCard(context, card, shareText) } }) {
                Icon(Icons.Filled.Share, contentDescription = loc.string("ui_share"))
            }
        }
    }) { modifier ->
        Column(
            modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp).padding(bottom = 30.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Text(month?.let { monthName(loc, it) } ?: loc.string("ui_year_summary_title"),
                style = MaterialTheme.typography.headlineMedium, fontWeight = FontWeight.Bold)
            YearPicker(loc, year, years) { year = it }
            MonthPicker(loc, month) { month = it }

            if (summary.isEmpty) {
                Text(loc.string("ui_year_empty"), style = MaterialTheme.typography.bodyMedium, textAlign = TextAlign.Center,
                    color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.7f), modifier = Modifier.padding(30.dp))
            } else {
                // The big number
                GlassCard(Modifier.fillMaxWidth(), tint = YEAR_TINT) {
                    Column(Modifier.fillMaxWidth().padding(vertical = 20.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                        Text("${summary.prayers}", fontSize = 56.sp, fontWeight = FontWeight.Bold)
                        Text(loc.string("ui_year_prayers"), style = MaterialTheme.typography.titleMedium,
                            color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.7f))
                    }
                }
                val tiles = buildList {
                    if (summary.rosaries > 0) add(Triple(summary.rosaries, "ui_year_rosaries", Icons.Filled.Workspaces))
                    if (summary.chaplets > 0) add(Triple(summary.chaplets, "ui_year_chaplets", Icons.Filled.WaterDrop))
                    if (summary.pompeianParts > 0) add(Triple(summary.pompeianParts, "ui_year_pompeian", Icons.Filled.CalendarMonth))
                    if (summary.roseDecades > 0) add(Triple(summary.roseDecades, "ui_year_rose", PrayIcons.rose))
                    add(Triple(summary.prayerDays, "ui_prayer_days", Icons.Filled.EventAvailable))
                    add(Triple(summary.longestStreak, "ui_year_longest_streak", Icons.Filled.LocalFireDepartment))
                    if (summary.answeredIntentions > 0) add(Triple(summary.answeredIntentions, "ui_year_answered", Icons.Filled.Verified))
                }
                // Two tiles in a row
                tiles.chunked(2).forEach { row ->
                    Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        row.forEach { (value, key, icon) -> Tile("$value", loc.string(key), icon, Modifier.weight(1f)) }
                        if (row.size == 1) Box(Modifier.weight(1f))
                    }
                }
                summary.topMysteries?.let {
                    WideTile(loc.string(it.titleKey), loc.string("ui_year_top_mysteries"), it.icon, it.tint)
                }
                summary.timeOfDay?.let {
                    WideTile(loc.string(it.titleKey), loc.string("ui_year_time_of_day"), it.icon, YEAR_TINT)
                }
                summary.busiestMonth?.let {
                    WideTile(monthName(loc, it), loc.string("ui_year_busiest_month"), Icons.Filled.BarChart, YEAR_TINT)
                }
            }
        }
    }
}

/** The year shown, with a choice when there are prayers from several years */
@Composable
private fun YearPicker(loc: Localizer, year: Int, years: List<Int>, onSelect: (Int) -> Unit) {
    var open by remember { mutableStateOf(false) }
    if (years.size <= 1) {
        Text("$year", style = MaterialTheme.typography.titleMedium, color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.7f))
        return
    }
    Box {
        TextButton(onClick = { open = true }, modifier = Modifier.semantics(mergeDescendants = true) {}) {
            Text("$year", style = MaterialTheme.typography.titleMedium)
            Icon(Icons.Filled.ArrowDropDown, contentDescription = loc.string("ui_year"))
        }
        PrayDropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            years.forEach {
                DropdownMenuItem(
                    text = { Text("$it") },
                    trailingIcon = { if (it == year) Icon(Icons.Filled.Check, null) },
                    onClick = { onSelect(it); open = false },
                )
            }
        }
    }
}

/** The year as a whole, or one of its months */
@Composable
private fun MonthPicker(loc: Localizer, month: Int?, onSelect: (Int?) -> Unit) {
    var open by remember { mutableStateOf(false) }
    Box {
        TextButton(onClick = { open = true }) {
            Text(month?.let { monthName(loc, it) } ?: loc.string("ui_year"), style = MaterialTheme.typography.titleSmall)
            Icon(Icons.Filled.ArrowDropDown, contentDescription = loc.string("ui_month"))
        }
        PrayDropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            (listOf<Int?>(null) + (1..12)).forEach { option ->
                DropdownMenuItem(
                    text = { Text(option?.let { monthName(loc, it) } ?: loc.string("ui_year")) },
                    trailingIcon = { if (option == month) Icon(Icons.Filled.Check, null) },
                    onClick = { onSelect(option); open = false },
                )
            }
        }
    }
}

@Composable
private fun Tile(value: String, label: String, icon: ImageVector, modifier: Modifier) {
    GlassCard(modifier) {
        Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Icon(icon, contentDescription = null, tint = YEAR_TINT)
            Text(value, fontSize = 28.sp, fontWeight = FontWeight.Bold)
            Text(label, style = MaterialTheme.typography.bodySmall, maxLines = 2, minLines = 2,
                color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.7f))
        }
    }
}

@Composable
private fun WideTile(value: String, label: String, icon: ImageVector, color: Color) {
    GlassCard(Modifier.fillMaxWidth()) {
        Row(Modifier.padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
            Icon(icon, contentDescription = null, tint = color, modifier = Modifier.width(36.dp))
            Column(Modifier.padding(start = 14.dp)) {
                Text(label, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.7f))
                Text(value, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
            }
        }
    }
}

/** The month in the app language (Latin – the number) */
private fun monthName(loc: Localizer, month: Int): String =
    if (loc.language == AppLanguage.LATIN) "$month"
    else Month.of(month).getDisplayName(TextStyle.FULL_STANDALONE, Locale.forLanguageTag(loc.language.code)).capitalizedFirst()
