package marekr.pray.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import kotlin.math.roundToInt

/**
 * A slider drawn like the one on iOS: a thin rounded track filled up to a white round thumb with a
 * soft shadow, no marks at the steps, and an icon at each end (e.g. a small and a large "A").
 * Each step gives a light tap.
 */
/** An icon at the end of a slider, in the secondary color */
@Composable
fun SliderIcon(icon: ImageVector, size: Dp = 20.dp) =
    Icon(icon, contentDescription = null, modifier = Modifier.size(size), tint = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.6f))

/** A letter at the end of a slider – a small and a large "A" for the text size, as on iOS */
@Composable
fun SliderLetter(size: androidx.compose.ui.unit.TextUnit) =
    androidx.compose.material3.Text("A", fontSize = size, color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.6f),
        fontWeight = androidx.compose.ui.text.font.FontWeight.Medium)

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PraySlider(
    value: Float,
    onValueChange: (Float) -> Unit,
    range: ClosedFloatingPointRange<Float>,
    steps: Int,
    label: String,
    valueText: String,
    /** What stands at each end, e.g. a small and a large "A" */
    start: (@Composable () -> Unit)? = null,
    end: (@Composable () -> Unit)? = null,
    haptics: Boolean = true,
) {
    val accent = MaterialTheme.colorScheme.primary
    val inactive = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.16f)
    val feedback = LocalHapticFeedback.current
    // Which step the value is on – a tap when it changes
    val step = if (steps > 0) ((value - range.start) / (range.endInclusive - range.start) * (steps + 1)).roundToInt() else 0
    val first = remember { intArrayOf(step) }
    LaunchedEffect(step) {
        if (step != first[0] && haptics) feedback.performHapticFeedback(HapticFeedbackType.SegmentTick)
        first[0] = step
    }
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        start?.invoke()
        val state = remember(steps, range) { SliderState(value, steps, range) }
        // A change from elsewhere (e.g. the defaults restored) moves the thumb too
        if (state.value != value) state.value = value
        Slider(
            state = state,
            onValueChange = { new ->
                state.value = new
                onValueChange(new)
            },
            modifier = Modifier.weight(1f).semantics {
                contentDescription = label
                stateDescription = valueText
            },
            thumb = {
                Box(
                    Modifier.size(28.dp)
                        .shadow(4.dp, CircleShape)
                        .background(Color.White, CircleShape)
                        .border(0.5.dp, Color.Black.copy(alpha = 0.06f), CircleShape),
                )
            },
            track = {
                val fraction = state.coercedValueAsFraction
                Canvas(Modifier.fillMaxWidth().height(4.dp)) {
                    val radius = CornerRadius(size.height / 2, size.height / 2)
                    drawRoundRect(inactive, cornerRadius = radius)
                    drawRoundRect(accent, size = Size(size.width * fraction, size.height), cornerRadius = radius, topLeft = Offset.Zero)
                }
            },
        )
        end?.invoke()
    }
}
