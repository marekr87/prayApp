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
import androidx.compose.material.icons.automirrored.filled.MenuBook
import androidx.compose.material.icons.filled.Notifications
import androidx.compose.material.icons.filled.WaterDrop
import androidx.compose.material.icons.filled.Workspaces
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import marekr.pray.AppLanguage
import marekr.pray.Liturgy
import marekr.pray.Localizer
import marekr.pray.MysterySet
import marekr.pray.Routes
import marekr.pray.capitalizedFirst
import java.time.DayOfWeek
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.util.Locale

/** A date by a pattern in the app language (Latin – numeric) */
private fun Localizer.formatPattern(date: LocalDate, pattern: String): String {
    if (language == AppLanguage.LATIN) return date.format(DateTimeFormatter.ofPattern("dd.MM."))
    val locale = Locale.forLanguageTag(language.code)
    return date.format(DateTimeFormatter.ofPattern(android.text.format.DateFormat.getBestDateTimePattern(locale, pattern), locale))
}

/** The home screen row: the season (with its color) and today's celebration */
@Composable
fun LiturgyRow(loc: Localizer, onClick: () -> Unit) {
    val today = LocalDate.now()
    val season = Liturgy.season(today)
    val feast = Liturgy.feasts(today, loc.language).firstOrNull()
    GlassCard(Modifier.fillMaxWidth(), onClick = onClick) {
        Row(Modifier.padding(18.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(52.dp).background(season.color.copy(alpha = 0.55f), CircleShape),
                contentAlignment = Alignment.Center) {
                Icon(Icons.AutoMirrored.Filled.MenuBook, contentDescription = null)
            }
            Column(Modifier.padding(start = 14.dp).weight(1f)) {
                Text(feast?.let { loc.string(it.titleKey) } ?: loc.string(season.titleKey),
                    style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold, maxLines = 2)
                Text(if (feast == null) loc.string("ui_liturgy") else loc.string(season.titleKey),
                    style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.75f))
            }
            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null,
                tint = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.6f))
        }
    }
}

/**
 * The liturgical day: the season with its color, today's celebration, prayers the app suggests
 * for today and the coming solemnities and feasts. Names only – no new prayer texts.
 */
@Composable
fun LiturgyScreen(loc: Localizer, onBack: () -> Unit, onOpen: (String) -> Unit) {
    val today = LocalDate.now()
    val season = Liturgy.season(today)

    TintedScreen(season.color, onBack) { modifier ->
        Column(
            modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp).padding(bottom = 30.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Text(loc.string("ui_liturgy"), style = MaterialTheme.typography.headlineLarge, fontWeight = FontWeight.Bold)

            // Today
            GlassCard(Modifier.fillMaxWidth(), tint = season.color) {
                Column(Modifier.fillMaxWidth().padding(20.dp), horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text(loc.formatPattern(today, "EEEEdMMMM").capitalizedFirst(), style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.7f))
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Box(Modifier.size(12.dp).background(season.color, CircleShape))
                        Text(loc.string(season.titleKey), style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
                    }
                    Liturgy.feasts(today, loc.language).forEach {
                        Text(loc.string(it.titleKey), style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold,
                            textAlign = TextAlign.Center)
                    }
                }
            }

            // Prayers for today (only those the app has)
            Text(loc.string("ui_liturgy_suggested"), style = MaterialTheme.typography.titleMedium,
                fontWeight = FontWeight.SemiBold, modifier = Modifier.padding(start = 4.dp))
            suggestions(loc, today).forEach { (text, icon, route) ->
                GlassCard(Modifier.fillMaxWidth(), onClick = { onOpen(route) }) {
                    Row(Modifier.padding(14.dp), verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        Icon(icon, contentDescription = null, tint = season.color, modifier = Modifier.width(28.dp))
                        Text(text, style = MaterialTheme.typography.bodyMedium, modifier = Modifier.weight(1f))
                        Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null,
                            tint = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.6f))
                    }
                }
            }

            // Coming feasts
            Text(loc.string("ui_liturgy_upcoming"), style = MaterialTheme.typography.titleMedium,
                fontWeight = FontWeight.SemiBold, modifier = Modifier.padding(start = 4.dp))
            GlassCard(Modifier.fillMaxWidth()) {
                Column {
                    Liturgy.upcoming(today.plusDays(1), 8, loc.language).forEachIndexed { index, (feast, date) ->
                        if (index > 0) HorizontalDivider(Modifier.padding(start = 16.dp))
                        Row(Modifier.padding(horizontal = 16.dp, vertical = 12.dp)) {
                            Text(loc.formatPattern(date, "dMMM"), style = MaterialTheme.typography.bodyMedium,
                                color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.7f), modifier = Modifier.width(70.dp))
                            Text(loc.string(feast.titleKey), style = MaterialTheme.typography.bodyMedium)
                        }
                    }
                }
            }

            Text(loc.string("ui_liturgy_hint"), style = MaterialTheme.typography.bodySmall, textAlign = TextAlign.Center,
                color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.7f),
                modifier = Modifier.fillMaxWidth().padding(horizontal = 8.dp))
        }
    }
}

/** Text, icon and route of each prayer suggested for the day – the same as on iOS */
private fun suggestions(loc: Localizer, today: LocalDate): List<Triple<String, ImageVector, String>> {
    val list = mutableListOf<Triple<String, ImageVector, String>>()
    if (Liturgy.isDivineMercyNovena(today)) list += Triple(loc.string("lit_tip_mercy_novena"), Icons.Filled.WaterDrop, Routes.CHAPLET)
    if (today.dayOfWeek == DayOfWeek.FRIDAY) list += Triple(loc.string("lit_tip_friday"), Icons.Filled.WaterDrop, Routes.CHAPLET)
    val set = MysterySet.forDay(today)
    when (today.monthValue) {
        10 -> list += Triple(loc.string("lit_tip_october"), Icons.Filled.Workspaces, Routes.rosary(set))
        5 -> list += Triple(loc.string("lit_tip_may"), Icons.Filled.Workspaces, Routes.rosary(set))
    }
    // Always: the rosary with the mysteries of the day, and the noon prayer of the season
    list += Triple("${loc.title("text_day_mysteries")}: ${loc.string(set.titleKey)}", set.icon, Routes.rosary(set))
    list += Triple(loc.string(if (Liturgy.isEasterSeason(today)) "lit_tip_regina" else "lit_tip_angelus"),
        Icons.Filled.Notifications, Routes.ANGELUS)
    return list
}
