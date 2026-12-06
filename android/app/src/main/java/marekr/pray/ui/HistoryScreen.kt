package marekr.pray.ui

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowLeft
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.AddCircleOutline
import androidx.compose.material.icons.filled.BarChart
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.LocalFireDepartment
import androidx.compose.material.icons.filled.Share
import androidx.compose.material.icons.filled.Verified
import androidx.compose.material.icons.outlined.Verified
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import marekr.pray.AppLanguage
import marekr.pray.AppState
import marekr.pray.Achievements
import marekr.pray.LanguageDomain
import marekr.pray.Localizer
import marekr.pray.MysterySet
import marekr.pray.PrayerLogEntry
import marekr.pray.RoseMystery
import marekr.pray.SessionInfo
import marekr.pray.roseMysteryFullTitle
import marekr.pray.roseName
import marekr.pray.capitalizedFirst
import java.time.Instant
import java.time.LocalDate
import java.time.YearMonth
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle
import java.util.Locale

private val LATIN_MONTHS = listOf("Ianuarius", "Februarius", "Martius", "Aprilis", "Maius", "Iunius",
    "Iulius", "Augustus", "September", "October", "November", "December")

/** Calendar of finished prayers, with adding prayers prayed elsewhere */
@Composable
fun HistoryScreen(loc: Localizer, app: AppState, onYearSummary: () -> Unit, onBack: () -> Unit) {
    var month by remember { mutableStateOf(YearMonth.now()) }
    var selected by remember { mutableStateOf(LocalDate.now()) }
    /** Prayer chosen to be added to the selected day (waiting for confirmation) */
    var pendingAdd by remember { mutableStateOf<String?>(null) }
    /** Entry waiting for confirmation of removal */
    var pendingRemoval by remember { mutableStateOf<PrayerLogEntry?>(null) }
    val context = LocalContext.current

    TintedScreen(
        SessionInfo.ROSARY_TINT,
        onBack,
        actions = {
            // The whole year in numbers
            IconButton(onClick = onYearSummary) {
                Icon(Icons.Filled.BarChart, contentDescription = loc.string("ui_year_summary"))
            }
            IconButton(onClick = { share(context, statsText(loc, app)) }) {
                Icon(Icons.Filled.Share, contentDescription = loc.string("ui_share"))
            }
        },
    ) { modifier ->
        Column(
            modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp).padding(bottom = 30.dp),
            verticalArrangement = Arrangement.spacedBy(18.dp),
        ) {
            Text(loc.string("ui_history"), style = MaterialTheme.typography.headlineLarge, fontWeight = FontWeight.Bold,
                textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth())
            StatsCard(loc, app)
            CalendarCard(loc, app, month, selected, onMonth = { month = it }, onSelect = { selected = it })
            DayCard(loc, app, selected, onAdd = { pendingAdd = it }, onRemove = { pendingRemoval = it })
        }
    }

    pendingAdd?.let { id ->
        PrayAlertDialog(
            onDismissRequest = { pendingAdd = null },
            title = { Text(loc.string("ui_mark_prayed_title")) },
            text = { Text(loc.string("ui_mark_prayed_message")) },
            confirmButton = {
                TextButton(onClick = {
                    app.addPrayerAfterwards(id, selected)
                    pendingAdd = null
                }) { Text(loc.string("ui_mark_prayed_confirm")) }
            },
            dismissButton = { TextButton(onClick = { pendingAdd = null }) { Text(loc.string("ui_cancel")) } },
        )
    }
    pendingRemoval?.let { entry ->
        PrayAlertDialog(
            onDismissRequest = { pendingRemoval = null },
            title = { Text(loc.string("ui_delete_entry_title")) },
            text = { Text(loc.string("ui_delete_entry_message")) },
            confirmButton = {
                TextButton(onClick = {
                    app.remove(entry)
                    pendingRemoval = null
                }) { Text(loc.string("ui_delete_entry"), color = MaterialTheme.colorScheme.error) }
            },
            dismissButton = { TextButton(onClick = { pendingRemoval = null }) { Text(loc.string("ui_cancel")) } },
        )
    }
}

/** Text for sharing: streak, number of prayers, achievements */
private fun statsText(loc: Localizer, app: AppState): String {
    val unlocked = app.achievements.values.count { it.isUnlocked }
    return listOf(
        "🙏 Pray",
        "🔥 ${loc.string("ui_streak")}: ${app.streak}",
        "📅 ${loc.string("ui_prayer_days")}: ${app.prayerDays.size}",
        "✅ ${loc.string("ui_completed")}: ${app.log.size}",
        "🏅 ${loc.string("ui_achievements")}: $unlocked / ${Achievements.all.size}",
    ).joinToString("\n")
}

@Composable
private fun StatsCard(loc: Localizer, app: AppState) {
    GlassCard(Modifier.fillMaxWidth(), tint = SessionInfo.ROSARY_TINT) {
        Column(Modifier.padding(18.dp), horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Row {
                StatItem(app.prayerDays.size, loc.string("ui_prayer_days"),
                    if (app.isTodayPrayerDay) Icons.Filled.Verified else Icons.Outlined.Verified, Modifier.weight(1f))
                StatItem(app.streak, loc.string("ui_streak"), Icons.Filled.LocalFireDepartment, Modifier.weight(1f))
            }
            Text(loc.string("ui_prayer_days_hint"), style = MaterialTheme.typography.bodySmall, textAlign = TextAlign.Center,
                color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.7f))
        }
    }
}

@Composable
private fun StatItem(value: Int, label: String, icon: ImageVector, modifier: Modifier) {
    Column(modifier, horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Icon(icon, contentDescription = null)
            Text(" $value", style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold)
        }
        Text(label, style = MaterialTheme.typography.labelMedium, textAlign = TextAlign.Center,
            color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.75f))
    }
}

@Composable
private fun CalendarCard(
    loc: Localizer,
    app: AppState,
    month: YearMonth,
    selected: LocalDate,
    onMonth: (YearMonth) -> Unit,
    onSelect: (LocalDate) -> Unit,
) {
    val byDay = app.log.groupBy { it.day }.filterKeys { YearMonth.from(it) == month }
    val monthCount = byDay.values.sumOf { it.size }
    // Days of the month with empty cells at the start (week starts on Monday)
    val leading = month.atDay(1).dayOfWeek.value - 1
    val cells: List<LocalDate?> = List(leading) { null } + (1..month.lengthOfMonth()).map { month.atDay(it) }
    val weekdays = loc.list("days_of_the_week").map { (it.split(" ").last()).take(2).capitalizedFirst() }
    val title = if (loc.language == AppLanguage.LATIN) "${LATIN_MONTHS[month.monthValue - 1]} ${month.year}"
        else month.format(DateTimeFormatter.ofPattern("LLLL yyyy", Locale.forLanguageTag(loc.language.code))).capitalizedFirst()

    GlassCard(Modifier.fillMaxWidth(), tint = SessionInfo.ROSARY_TINT) {
        Column(Modifier.padding(18.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                IconButton(onClick = { onMonth(month.minusMonths(1)) }) {
                    Icon(Icons.AutoMirrored.Filled.KeyboardArrowLeft, contentDescription = null)
                }
                Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
                    Text(title, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
                    Text("${loc.string("ui_completed")}: $monthCount", style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.7f))
                }
                IconButton(onClick = { onMonth(month.plusMonths(1)) }) {
                    Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null)
                }
            }
            Row {
                weekdays.forEach {
                    Text(it, Modifier.weight(1f), style = MaterialTheme.typography.labelSmall, textAlign = TextAlign.Center,
                        color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.6f))
                }
            }
            cells.chunked(7).forEach { week ->
                Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                    for (i in 0 until 7) {
                        val day = week.getOrNull(i)
                        Box(Modifier.weight(1f)) {
                            if (day != null) DayCell(day, byDay[day].orEmpty(), day == selected) { onSelect(day) }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun DayCell(day: LocalDate, entries: List<PrayerLogEntry>, isSelected: Boolean, onClick: () -> Unit) {
    val isToday = day == LocalDate.now()
    val shape = RoundedCornerShape(12.dp)
    val onSurface = MaterialTheme.colorScheme.onSurface
    Column(
        Modifier
            .fillMaxWidth()
            .heightIn(min = 46.dp)
            .background(onSurface.copy(alpha = if (isSelected) 0.22f else if (entries.isEmpty()) 0f else 0.07f), shape)
            .border(1.dp, if (isToday) onSurface.copy(alpha = 0.6f) else Color.Transparent, shape)
            .combinedClickable(onClick = onClick)
            .padding(vertical = 6.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        Text("${day.dayOfMonth}", style = MaterialTheme.typography.bodyMedium,
            fontWeight = if (isToday) FontWeight.Bold else FontWeight.Normal)
        Row(Modifier.height(7.dp), horizontalArrangement = Arrangement.spacedBy(2.dp)) {
            entries.take(3).forEach {
                Box(Modifier.size(6.dp).background(SessionInfo.tint(it.sessionId), CircleShape))
            }
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun DayCard(
    loc: Localizer,
    app: AppState,
    selected: LocalDate,
    onAdd: (String) -> Unit,
    onRemove: (PrayerLogEntry) -> Unit,
) {
    val entries = app.entries(selected)
    var menuOpen by remember { mutableStateOf(false) }

    GlassCard(Modifier.fillMaxWidth()) {
        Column(Modifier.padding(18.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Text(
                selected.format(DateTimeFormatter.ofPattern("EEEE, d MMMM", Locale.forLanguageTag(loc.language.code)))
                    .takeIf { loc.language != AppLanguage.LATIN }?.capitalizedFirst()
                    ?: loc.format(selected, FormatStyle.MEDIUM),
                style = MaterialTheme.typography.titleMedium,
                fontWeight = FontWeight.SemiBold,
            )
            if (entries.isEmpty()) {
                Text(loc.string("ui_no_prayers"), style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.7f))
            }
            entries.forEach { entry ->
                // Only entries marked outside the app can be removed (touch and hold)
                val removable = app.canRemove(entry)
                EntryRow(loc, app, entry, Modifier.combinedClickable(
                    onClick = {},
                    onLongClick = if (removable) ({ onRemove(entry) }) else null,
                ))
            }
            if (app.canAddPrayer(selected)) {
                Box {
                    OutlinedButton(onClick = { menuOpen = true }, modifier = Modifier.fillMaxWidth()) {
                        Icon(Icons.Filled.AddCircleOutline, contentDescription = null, modifier = Modifier.size(18.dp))
                        Text(" ${loc.string("ui_add_prayer")}", fontWeight = FontWeight.SemiBold)
                    }
                    PrayDropdownMenu(expanded = menuOpen, onDismissRequest = { menuOpen = false }) {
                        fun item(id: String, label: String) = @Composable {
                            DropdownMenuItem(
                                text = { Text(label) },
                                leadingIcon = { Icon(PrayIcons.session(id), contentDescription = null) },
                                onClick = {
                                    menuOpen = false
                                    onAdd(id)
                                },
                            )
                        }
                        MenuHeader(loc.title("text_rosary"))
                        MysterySet.entries.forEach { item("rosary.${it.rawValue}", loc.string(it.titleKey, LanguageDomain.ROSARY))() }
                        HorizontalDivider()
                        MenuHeader(loc.title("text_rosary_additions"))
                        MysterySet.entries.forEach {
                            item("${SessionInfo.ADDITIONS_PREFIX}${it.rawValue}", loc.string(it.titleKey, LanguageDomain.ROSARY))()
                        }
                        HorizontalDivider()
                        item("chaplet", loc.title("text_chaplet"))()
                        // Each rose separately – the decade is added to the right rose with that day's mystery
                        app.roses.forEach { rose ->
                            item(rose.sessionId, if (app.roses.size > 1) loc.roseName(rose, app.roses) else loc.title("text_rose"))()
                        }
                    }
                }
            }
        }
    }
}

/** Small grey title of a group of menu items, like a section header in an iOS menu */
@Composable
fun MenuHeader(text: String) {
    Text(text, style = MaterialTheme.typography.labelMedium, modifier = Modifier.padding(horizontal = 12.dp, vertical = 6.dp),
        color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.6f))
}

/** The prayer name; for a rose also the name of the rose, e.g. "Living Rosary · Rose of St. Joseph" */
private fun entryTitle(loc: Localizer, app: AppState, entry: PrayerLogEntry): String {
    val rose = SessionInfo.roseId(entry.sessionId)?.let { app.rose(it) }
    if (rose == null || (rose.name.isEmpty() && app.roses.size <= 1)) return loc.sessionTitle(entry.sessionId)
    // An unnamed rose is already called "Living Rosary 2"
    return if (rose.name.isEmpty()) loc.roseName(rose, app.roses) else "${loc.title("text_rose")} · ${rose.name}"
}

@Composable
private fun EntryRow(loc: Localizer, app: AppState, entry: PrayerLogEntry, modifier: Modifier) {
    Row(modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        Box(Modifier.size(38.dp).background(SessionInfo.tint(entry.sessionId).copy(alpha = 0.55f), CircleShape),
            contentAlignment = Alignment.Center) {
            Icon(PrayIcons.session(entry.sessionId), contentDescription = null, modifier = Modifier.size(20.dp))
        }
        Column(Modifier.weight(1f)) {
            Text(entryTitle(loc, app, entry), style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.Medium)
            entry.roseMystery?.let { RoseMystery.fromId(it) }?.let {
                Text(loc.roseMysteryFullTitle(it), style = MaterialTheme.typography.labelSmall,
                    color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.7f))
            }
            entry.intention?.let {
                val secondary = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.7f)
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                    Icon(Icons.Filled.Favorite, contentDescription = loc.string("ui_in_intention"), Modifier.size(12.dp), tint = secondary)
                    Text(it, style = MaterialTheme.typography.labelSmall, maxLines = 2, color = secondary)
                }
            }
            if (entry.outsideApp == true) {
                Text(loc.string("ui_outside_app"), style = MaterialTheme.typography.labelSmall,
                    color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.7f))
            }
        }
        if (entry.timeUnknown != true) {
            Text(
                Instant.ofEpochMilli(entry.date).atZone(ZoneId.systemDefault()).toLocalTime()
                    .format(DateTimeFormatter.ofLocalizedTime(FormatStyle.SHORT).withLocale(Locale.forLanguageTag(loc.language.code))),
                style = MaterialTheme.typography.labelMedium,
                color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.7f),
            )
        }
        Spacer(Modifier.size(0.dp))
    }
}
