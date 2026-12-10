package marekr.pray.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import marekr.pray.Localizer
import marekr.pray.PrayerSession
import kotlin.math.abs

// MARK: - Counting with a rosary in hand

/**
 * Counting mode: for praying with a real rosary or in church. A dark screen without the texts –
 * a tap anywhere is the next bead, a swipe to the right goes back. The prayer screen underneath
 * moves along, so its haptics (a stronger one at each new decade) let you count without looking.
 */
@Composable
fun BeadCounterScreen(
    session: PrayerSession,
    index: Int,
    loc: Localizer,
    /** Moves the prayer to a step */
    onMove: (Int) -> Unit,
    /** After the last step: the prayer is finished */
    onFinish: () -> Unit,
    onClose: () -> Unit,
) {
    val step = session.steps[index]
    fun content(key: String) = loc.string(key, session.domain)
    fun advance() = if (index == session.steps.lastIndex) onFinish() else onMove(index + 1)
    fun back() { if (index > 0) onMove(index - 1) }

    /** "3. The Crowning with Thorns" or "3 / 5", like the heading of the prayer screen */
    val decadeTitle = step.decade?.let { decade ->
        session.mysterySet?.let { "$decade. ${content(it.mysteryKey(decade))}" } ?: "$decade / 5"
    }

    Dialog(
        onDismissRequest = onClose,
        properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false),
    ) {
        Box(
            Modifier
                .fillMaxSize()
                .background(Color.Black)
                .pointerInput(index) { detectTapGestures { advance() } }
                .pointerInput(index) {
                    var total = 0f
                    detectHorizontalDragGestures(
                        onDragStart = { total = 0f },
                        onDragEnd = {
                            if (abs(total) > 40.dp.toPx()) { if (total > 0) back() else advance() }
                        },
                    ) { _, amount -> total += amount }
                }
                // TalkBack: actions for both directions
                .semantics {
                    customActions = listOf(
                        CustomAccessibilityAction(loc.string("ui_next")) { advance(); true },
                        CustomAccessibilityAction(loc.string("ui_back")) { back(); true },
                    )
                },
        ) {
            Column(
                Modifier.fillMaxSize().safeDrawingPadding().padding(horizontal = 28.dp, vertical = 12.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(28.dp),
            ) {
                Spacer(Modifier.weight(1f))
                decadeTitle?.let {
                    Text(it, style = MaterialTheme.typography.titleMedium, textAlign = TextAlign.Center,
                        color = Color.White.copy(alpha = 0.55f))
                }
                Text(content(step.titleKey), style = MaterialTheme.typography.headlineMedium, fontWeight = FontWeight.SemiBold,
                    textAlign = TextAlign.Center, color = Color.White.copy(alpha = 0.8f))
                step.beadTotal?.let { total ->
                    Text("${step.beadFilled} / $total", fontSize = 64.sp, fontWeight = FontWeight.Light,
                        color = session.tint.copy(alpha = 0.9f))
                    Box(Modifier.background(Color.Transparent)) {
                        MaterialTheme(colorScheme = MaterialTheme.colorScheme.copy(onSurface = Color.White)) {
                            BeadTracker(total, step.beadFilled, session.tint, showsCount = false)
                        }
                    }
                }
                Spacer(Modifier.weight(1f))
                Text(loc.string(if (step.beadTotal == null) "ui_counter_hint_steps" else "ui_counter_hint"),
                    style = MaterialTheme.typography.bodySmall, textAlign = TextAlign.Center,
                    color = Color.White.copy(alpha = 0.4f))
                Text("${index + 1} / ${session.steps.size}", style = MaterialTheme.typography.labelSmall,
                    color = Color.White.copy(alpha = 0.35f))
            }
            IconButton(
                onClick = onClose,
                modifier = Modifier.align(Alignment.TopEnd).safeDrawingPadding().padding(16.dp)
                    .size(48.dp).background(Color.White.copy(alpha = 0.12f), androidx.compose.foundation.shape.CircleShape),
            ) {
                Icon(Icons.Filled.Close, contentDescription = loc.string("ui_done"), tint = Color.White)
            }
        }
    }
}
