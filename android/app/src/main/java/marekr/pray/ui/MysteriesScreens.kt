package marekr.pray.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.EmojiEvents
import androidx.compose.material.icons.filled.WaterDrop
import androidx.compose.material.icons.filled.WbSunny
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import marekr.pray.AppState
import marekr.pray.LanguageDomain
import marekr.pray.Localizer
import marekr.pray.MysterySet
import marekr.pray.PompeianProgress
import marekr.pray.RosaryAdditions
import marekr.pray.capitalizedFirst
import marekr.pray.SessionInfo
import marekr.pray.SessionProgress

val MysterySet.icon: ImageVector
    get() = when (this) {
        MysterySet.JOYFULL -> Icons.Filled.WbSunny
        MysterySet.LUMINOUS -> Icons.Filled.AutoAwesome
        MysterySet.SORROWFUL -> Icons.Filled.WaterDrop
        MysterySet.GLORIOUS -> Icons.Filled.EmojiEvents
    }

/** A screen with a back button over the tinted background */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun TintedScreen(
    tint: Color,
    onBack: () -> Unit,
    actions: @Composable () -> Unit = {},
    /** The globe next to the other buttons; prayers have the language in their own "…" menu */
    showsLanguage: Boolean = true,
    content: @Composable (Modifier) -> Unit,
) {
    val loc = LocalLocalizer.current
    TintedBackground(tint) {
        Scaffold(
            containerColor = Color.Transparent,
            topBar = {
                TopAppBar(
                    title = {},
                    colors = TopAppBarDefaults.topAppBarColors(containerColor = Color.Transparent),
                    navigationIcon = {
                        GlassButtons(Modifier.padding(start = 8.dp)) {
                            IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = null) }
                        }
                    },
                    actions = {
                        // The buttons together on one glass capsule, as on iOS
                        GlassButtons(Modifier.padding(end = 8.dp)) {
                            actions()
                            if (showsLanguage && loc != null) LanguageMenu(loc, showsName = false)
                        }
                    },
                )
            },
        ) { padding -> content(Modifier.padding(padding)) }
    }
}

/**
 * Choice of rosary part – the one suggested for today is at the top.
 * With `additions` the same screen opens the rosary with additions, with a choice of mode and form.
 */
@Composable
fun MysteriesScreen(
    loc: Localizer,
    progress: SessionProgress,
    additions: RosaryAdditions? = null,
    onBack: () -> Unit,
    onSelect: (MysterySet) -> Unit,
) {
    val today = MysterySet.forDay()
    val ordered = listOf(today) + MysterySet.entries.filter { it != today }
    val prefix = if (additions != null) SessionInfo.ADDITIONS_PREFIX else "rosary."

    TintedScreen(today.tint, onBack) { modifier ->
        Column(
            modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp)
                .padding(bottom = 30.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Text(
                loc.title(if (additions != null) "text_rosary_additions" else "text_rosary"),
                style = MaterialTheme.typography.headlineLarge,
                fontWeight = FontWeight.Bold,
                textAlign = TextAlign.Center,
                modifier = Modifier.fillMaxWidth(),
            )
            if (additions != null) AdditionsOptions(loc, additions)
            ordered.forEach { set ->
                MysterySetCard(loc, set, isToday = set == today,
                    inProgress = progress.index("$prefix${set.rawValue}") > 0) { onSelect(set) }
            }
        }
    }
}

/** Ready additions or own ones, full or short form – each with a short explanation */
@Composable
private fun AdditionsOptions(loc: Localizer, additions: RosaryAdditions) {
    var mode by remember { mutableStateOf(additions.mode) }
    var form by remember { mutableStateOf(additions.form) }

    GlassCard(Modifier.fillMaxWidth(), tint = RosaryAdditions.TINT) {
        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Segmented(RosaryAdditions.Mode.entries, mode, { loc.string(it.titleKey) }) {
                mode = it
                additions.mode = it
            }
            Hint(loc.string("${mode.titleKey}_hint"))
            HorizontalDivider(Modifier.padding(vertical = 2.dp))
            // Full: “Holy Mary” on every bead; short: only on the 10th bead
            Segmented(RosaryAdditions.Form.entries, form, { loc.string(it.titleKey) }) {
                form = it
                additions.form = it
            }
            Hint(loc.string("${form.titleKey}_hint"))
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun <T> Segmented(options: List<T>, selected: T, label: (T) -> String, onSelect: (T) -> Unit) {
    SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
        options.forEachIndexed { index, option ->
            SegmentedButton(
                selected = option == selected,
                onClick = { onSelect(option) },
                shape = SegmentedButtonDefaults.itemShape(index, options.size),
            ) { Text(label(option), maxLines = 1) }
        }
    }
}

@Composable
private fun Hint(text: String) {
    Text(text, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.85f))
}

/** A rosary part: its days, the five mysteries, and badges for today and for a prayer in progress */
@Composable
private fun MysterySetCard(loc: Localizer, set: MysterySet, isToday: Boolean, inProgress: Boolean, onClick: () -> Unit) {
    val dayNames = loc.list("days_of_the_week")
    val days = set.weekdayIndexes.mapNotNull { dayNames.getOrNull(it)?.capitalizedFirst() }.joinToString(", ")

    GlassCard(Modifier.fillMaxWidth(), tint = set.tint.copy(alpha = if (isToday) 1f else 0.5f), onClick = onClick) {
        Column(Modifier.padding(18.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            if (isToday || inProgress) {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    if (isToday) Badge(loc.string("ui_suggested_today"), set.tint)
                    if (inProgress) Badge(loc.string("ui_resume"), MaterialTheme.colorScheme.surface)
                }
            }
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                Box(Modifier.size(44.dp).background(set.tint.copy(alpha = 0.5f), CircleShape), contentAlignment = Alignment.Center) {
                    Icon(set.icon, contentDescription = null)
                }
                Column(Modifier.weight(1f)) {
                    Text(loc.string(set.titleKey, LanguageDomain.ROSARY), style = MaterialTheme.typography.titleLarge,
                        fontWeight = FontWeight.Bold)
                    Text(days, style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.7f))
                }
                Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null,
                    tint = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.6f))
            }
            Column(verticalArrangement = Arrangement.spacedBy(5.dp)) {
                for (number in 1..5) {
                    Text("$number. ${loc.string(set.mysteryKey(number), LanguageDomain.ROSARY)}",
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurface.copy(alpha = if (isToday) 0.92f else 0.8f))
                }
            }
        }
    }
}

@Composable
private fun Badge(text: String, tint: Color) {
    Text(
        text,
        style = MaterialTheme.typography.labelMedium,
        fontWeight = FontWeight.SemiBold,
        modifier = Modifier.background(tint.copy(alpha = 0.6f), CircleShape).padding(horizontal = 10.dp, vertical = 4.dp),
    )
}

/** The 54-day novena: the current day and its three parts */
@Composable
fun PompeianScreen(loc: Localizer, app: AppState, onBack: () -> Unit, onSelect: (MysterySet) -> Unit) {
    val progress = app.pompeian
    var confirmReset by remember { mutableStateOf(false) }

    TintedScreen(
        SessionInfo.POMPEIAN_TINT,
        onBack,
        actions = { TextButton(onClick = { confirmReset = true }) { Text(loc.string("ui_reset")) } },
    ) { modifier ->
        Column(
            modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp)
                .padding(bottom = 30.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Text(
                loc.title("text_pompeian"),
                style = MaterialTheme.typography.headlineLarge,
                fontWeight = FontWeight.Bold,
                textAlign = TextAlign.Center,
                modifier = Modifier.fillMaxWidth(),
            )
            GlassCard(Modifier.fillMaxWidth(), tint = SessionInfo.POMPEIAN_TINT) {
                Column(
                    Modifier.padding(20.dp).fillMaxWidth(),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    if (progress.isFinished) {
                        Text(loc.string("ui_completed"), style = MaterialTheme.typography.headlineSmall)
                    } else {
                        Text(loc.string("ui_day").uppercase(), style = MaterialTheme.typography.labelLarge)
                        Text(
                            "${progress.displayDay} / ${PompeianProgress.TOTAL_DAYS}",
                            style = MaterialTheme.typography.displaySmall,
                            fontWeight = FontWeight.Bold,
                        )
                        Text(loc.string(if (progress.isPetition) "ui_petition" else "ui_thanksgiving"))
                    }
                    LinearProgressIndicator(
                        progress = { progress.fraction },
                        modifier = Modifier.fillMaxWidth().padding(top = 8.dp),
                        color = MaterialTheme.colorScheme.primary,
                    )
                }
            }
            MysterySet.pompeianParts.forEach { set ->
                val done = app.isPompeianPartDone(set)
                val subtitle = when {
                    done -> loc.string("ui_completed")
                    app.progress.index("pompeian.${set.rawValue}") > 0 -> loc.string("ui_resume")
                    else -> null
                }
                PrayerCard(
                    if (done) Icons.Filled.CheckCircle else set.icon,
                    loc.string(set.titleKey, LanguageDomain.POMPEIAN),
                    subtitle,
                    set.tint,
                ) { onSelect(set) }
            }
        }
    }

    if (confirmReset) {
        PrayAlertDialog(
            onDismissRequest = { confirmReset = false },
            title = { Text(loc.string("ui_reset")) },
            confirmButton = {
                TextButton(onClick = {
                    app.resetPompeian()
                    confirmReset = false
                }) { Text(loc.string("ui_reset"), color = MaterialTheme.colorScheme.error) }
            },
            dismissButton = { TextButton(onClick = { confirmReset = false }) { Text(loc.string("ui_cancel")) } },
        )
    }
}
