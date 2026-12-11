package marekr.pray.wear

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowLeft
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.CalendarMonth
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Eco
import androidx.compose.material.icons.filled.EmojiEvents
import androidx.compose.material.icons.filled.FilterVintage
import androidx.compose.material.icons.filled.FormatQuote
import androidx.compose.material.icons.filled.Notifications
import androidx.compose.material.icons.filled.PhoneAndroid
import androidx.compose.material.icons.filled.WaterDrop
import androidx.compose.material.icons.filled.WbSunny
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.Workspaces
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.wear.compose.foundation.lazy.ScalingLazyColumn
import androidx.wear.compose.foundation.lazy.TransformingLazyColumn
import androidx.wear.compose.foundation.lazy.rememberTransformingLazyColumnState
import androidx.wear.compose.foundation.lazy.items
import androidx.wear.compose.foundation.lazy.rememberScalingLazyListState
import androidx.wear.compose.material3.AppScaffold
import androidx.wear.compose.material3.Button
import androidx.wear.compose.material3.ButtonDefaults
import androidx.wear.compose.material3.FilledIconButton
import androidx.wear.compose.material3.FilledTonalIconButton
import androidx.wear.compose.material3.Icon
import androidx.wear.compose.material3.IconButtonDefaults
import androidx.wear.compose.material3.ListHeader
import androidx.wear.compose.material3.MaterialTheme
import androidx.wear.compose.material3.ScreenScaffold
import androidx.wear.compose.material3.Text
import androidx.wear.compose.navigation.SwipeDismissableNavHost
import androidx.wear.compose.navigation.composable
import androidx.wear.compose.navigation.rememberSwipeDismissableNavController
import java.time.LocalDate
import java.util.Locale

/** The prayers of the phone on the watch: a menu like the phone's "Prayers", then one step at a time */
class WatchActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        WatchSession.start(this)
        val progress = PrayerProgress(this)
        setContent {
            MaterialTheme {
                AppScaffold {
                    val snapshot = WatchSession.snapshot
                    val prayer = progress.prayerId?.let { snapshot?.prayer(it) }
                    if (snapshot != null && prayer != null) {
                        PrayerScreen(snapshot, prayer, progress)
                    } else {
                        Menu(snapshot, progress)
                    }
                }
            }
        }
    }
}

private fun Int.color() = Color(this)

private fun icon(name: String): ImageVector = when (name) {
    "rosary" -> Icons.Filled.Workspaces
    "additions" -> Icons.Filled.FormatQuote
    "chaplet" -> Icons.Filled.WaterDrop
    "pompeian" -> Icons.Filled.CalendarMonth
    "rose" -> Icons.Filled.FilterVintage
    "angelus" -> Icons.Filled.Notifications
    "joyfull" -> Icons.Filled.WbSunny
    "luminous" -> Icons.Filled.AutoAwesome
    "sorrowful" -> Icons.Filled.WaterDrop
    "glorious" -> Icons.Filled.EmojiEvents
    else -> Icons.Filled.Workspaces
}

// MARK: - The prayers to choose (the same cards as "Prayers" on the phone)

@Composable
private fun Menu(snapshot: WearSnapshot?, progress: PrayerProgress) {
    val nav = rememberSwipeDismissableNavController()
    SwipeDismissableNavHost(navController = nav, startDestination = "home") {
        composable("home") { Home(snapshot, progress) { nav.navigate("section/$it") } }
        composable("section/{id}") { entry ->
            val section = snapshot?.sections?.firstOrNull { it.id == entry.arguments?.getString("id") }
            if (snapshot != null && section != null) SectionScreen(snapshot, section, progress)
        }
    }
}

@Composable
private fun Home(snapshot: WearSnapshot?, progress: PrayerProgress, openSection: (String) -> Unit) {
    val state = rememberScalingLazyListState()
    ScreenScaffold(scrollState = state) { padding ->
        ScalingLazyColumn(state = state, contentPadding = padding, modifier = Modifier.fillMaxSize()) {
            item { ListHeader { Text("Pray") } }
            if (snapshot == null) {
                // The prayers come from the phone, in the languages chosen there
                item {
                    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        Icon(Icons.Filled.PhoneAndroid, contentDescription = null)
                        Text(openOnPhone(), textAlign = TextAlign.Center, style = MaterialTheme.typography.bodySmall)
                    }
                }
            } else {
                items(snapshot.sections, key = { it.id }) { section ->
                    MenuButton(section.title, section.subtitle, icon(section.icon), section.tint.color()) {
                        // With one prayer it opens at once
                        if (section.prayers.size == 1) progress.begin(section.prayers.first()) else openSection(section.id)
                    }
                }
            }
        }
    }
}

/** The prayers of one card: the parts of the rosary (today's first), the novena parts, the roses */
@Composable
private fun SectionScreen(snapshot: WearSnapshot, section: WearSnapshot.Section, progress: PrayerProgress) {
    val today = snapshot.days[LocalDate.now().toEpochDay()]
    val prayers = section.prayers.mapNotNull { snapshot.prayer(it) }
    val isToday = { p: WearSnapshot.Prayer -> today != null && p.id.endsWith(".$today") }
    // Today's mysteries first, as on the phone (not for the novena – its parts go in order)
    val ordered = if (section.id == "pompeian") prayers else prayers.filter(isToday) + prayers.filterNot(isToday)
    val state = rememberScalingLazyListState()
    ScreenScaffold(scrollState = state) { padding ->
        ScalingLazyColumn(state = state, contentPadding = padding, modifier = Modifier.fillMaxSize()) {
            item { ListHeader { Text(section.title, textAlign = TextAlign.Center) } }
            items(ordered, key = { it.id }) { prayer ->
                val done = prayer.id in section.done
                val rose = section.id == "rose"
                val label = if (rose) prayer.title else prayer.subtitle ?: prayer.title
                val secondary = when {
                    rose -> prayer.subtitle
                    section.id != "pompeian" && isToday(prayer) -> snapshot.word("dayMysteries", "")
                    else -> null
                }
                MenuButton(label, secondary, if (done) Icons.Filled.CheckCircle else icon(prayer.icon), prayer.tint.color()) {
                    progress.begin(prayer.id)
                }
            }
        }
    }
}

@Composable
private fun MenuButton(title: String, subtitle: String?, icon: ImageVector, tint: Color, onClick: () -> Unit) {
    Button(
        onClick = onClick,
        modifier = Modifier.fillMaxWidth(),
        colors = ButtonDefaults.filledTonalButtonColors(),
        icon = { Icon(icon, contentDescription = null, tint = tint) },
        label = { Text(title, maxLines = 2) },
        secondaryLabel = subtitle?.let { { Text(it, maxLines = 3) } },
    )
}

/** Before the phone has sent anything – in the watch's language */
private fun openOnPhone(): String = when (Locale.getDefault().language) {
    "pl" -> "Otwórz Pray na telefonie, aby przesłać modlitwy."
    "de" -> "Öffne Pray auf dem Telefon, um die Gebete zu übertragen."
    "fr" -> "Ouvre Pray sur le téléphone pour transférer les prières."
    "it" -> "Apri Pray sul telefono per trasferire le preghiere."
    "es" -> "Abre Pray en el teléfono para enviar las oraciones."
    "pt" -> "Abra o Pray no telefone para enviar as orações."
    "nl" -> "Open Pray op je telefoon om de gebeden over te zetten."
    "sv" -> "Öppna Pray på telefonen för att föra över bönerna."
    "hr" -> "Otvori Pray na telefonu da preneseš molitve."
    "tr" -> "Duaları aktarmak için telefonda Pray’i aç."
    else -> "Open Pray on your phone to send the prayers."
}

// MARK: - Praying, step by step

/**
 * One step at a time, like the cards on the phone: the decade, the prayer and its text.
 * A tap on the text or the button goes on; the crown scrolls a long text.
 */
@Composable
private fun PrayerScreen(snapshot: WearSnapshot, prayer: WearSnapshot.Prayer, progress: PrayerProgress) {
    val tint = prayer.tint.color()
    val haptics = LocalHapticFeedback.current
    fun advance() {
        when (progress.advance(prayer)) {
            // A different tap at a new decade and at the end – counting without looking
            PrayerProgress.Move.FINISHED, PrayerProgress.Move.NEW_DECADE -> haptics.performHapticFeedback(HapticFeedbackType.LongPress)
            PrayerProgress.Move.STEP -> haptics.performHapticFeedback(HapticFeedbackType.SegmentTick)
            PrayerProgress.Move.NONE -> {}
        }
    }

    if (progress.step >= prayer.steps.size) {
        Finished(snapshot, tint) { progress.close() }
        return
    }
    val step = prayer.steps[progress.step]
    // Each step starts at the top
    val state = rememberTransformingLazyColumnState()
    LaunchedEffect(progress.step) { state.scrollToItem(0) }
    // A small screen: at most half as large again as the system text
    val scale = snapshot.textScale.coerceIn(0.85f, 1.5f)
    ScreenScaffold(scrollState = state) { padding ->
        // A tap anywhere on the step goes on (the buttons and ✕ keep their own taps)
        TransformingLazyColumn(state = state, contentPadding = padding,
            modifier = Modifier.fillMaxSize().clickable(interactionSource = null, indication = null) { advance() },
            verticalArrangement = Arrangement.spacedBy(4.dp)) {
            item {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    // Closes the prayer; the place in it is forgotten (as the ✕ on the Apple Watch)
                    Icon(Icons.Filled.Close, contentDescription = snapshot.word("close", "Close"),
                        modifier = Modifier.size(20.dp).clip().clickable { progress.close() })
                    Text("${progress.step + 1} / ${prayer.steps.size}", style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }
            (step.heading ?: prayer.subtitle)?.let { item { Text(it, color = tint, style = MaterialTheme.typography.labelSmall,
                fontWeight = FontWeight.SemiBold, textAlign = TextAlign.Center) } }
            step.badge?.let {
                item {
                    Text(it, style = MaterialTheme.typography.labelSmall, fontWeight = FontWeight.SemiBold,
                        modifier = Modifier.background(tint.copy(alpha = 0.3f), CircleShape).padding(horizontal = 8.dp, vertical = 2.dp))
                }
            }
            item {
                Text(step.title, fontWeight = FontWeight.Bold, textAlign = TextAlign.Center,
                    fontSize = (16 * (if (step.isAnnouncement) 1.15f else 1f) * minOf(scale, 1.25f)).sp)
            }
            step.fruit?.let {
                item {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Filled.Eco, null, Modifier.size(12.dp), tint = MaterialTheme.colorScheme.onSurfaceVariant)
                        Text(" $it", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant,
                            textAlign = TextAlign.Center)
                    }
                }
            }
            step.beadTotal?.takeIf { !step.isAnnouncement }?.let { total -> item { Beads(total, step.beadFilled, tint) } }
            item {
                Text(snapshot.texts.getOrNull(step.text).orEmpty(), textAlign = TextAlign.Center,
                    fontSize = (14 * scale).sp, fontWeight = if (snapshot.boldText) FontWeight.SemiBold else FontWeight.Normal,
                    modifier = Modifier.fillMaxWidth().padding(4.dp))
            }
            item {
                Row(horizontalArrangement = Arrangement.spacedBy(12.dp), modifier = Modifier.padding(top = 6.dp)) {
                    FilledTonalIconButton(onClick = { progress.back() }, enabled = progress.step > 0) {
                        Icon(Icons.AutoMirrored.Filled.KeyboardArrowLeft, contentDescription = snapshot.word("back", "Back"))
                    }
                    val isLast = progress.step == prayer.steps.size - 1
                    FilledIconButton(onClick = { advance() },
                        colors = IconButtonDefaults.filledIconButtonColors(containerColor = tint, contentColor = Color.White)) {
                        Icon(if (isLast) Icons.Filled.Check else Icons.AutoMirrored.Filled.KeyboardArrowRight,
                            contentDescription = if (isLast) snapshot.word("finish", "Finish") else snapshot.word("next", "Next"))
                    }
                }
            }
        }
    }
}

private fun Modifier.clip(): Modifier = this.clip(RoundedCornerShape(12.dp))

/** The beads of a decade, like the counter on the phone */
@Composable
private fun Beads(total: Int, filled: Int, tint: Color) {
    Row(horizontalArrangement = Arrangement.spacedBy(4.dp), modifier = Modifier.semantics { contentDescription = "$filled / $total" }) {
        for (bead in 1..maxOf(total, 1)) {
            Box(Modifier.size(7.dp).background(if (bead <= filled) tint else Color.Gray.copy(alpha = 0.35f), CircleShape))
        }
    }
}

@Composable
private fun Finished(snapshot: WearSnapshot, tint: Color, onDone: () -> Unit) {
    val haptics = LocalHapticFeedback.current
    LaunchedEffect(Unit) { haptics.performHapticFeedback(HapticFeedbackType.Confirm) }
    ScreenScaffold { padding ->
        Column(Modifier.fillMaxSize().padding(padding), horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterVertically)) {
            Icon(Icons.Filled.CheckCircle, contentDescription = null, tint = tint, modifier = Modifier.size(44.dp))
            Text(snapshot.word("finished", "✓"), style = MaterialTheme.typography.titleMedium)
            Button(onClick = onDone, label = { Text(snapshot.word("done", "OK")) })
        }
    }
}
