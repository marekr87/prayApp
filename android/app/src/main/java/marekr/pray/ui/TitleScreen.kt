package marekr.pray.ui

import android.graphics.BlurMaskFilter
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.VectorConverter
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.keyframes
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowLeft
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch
import marekr.pray.Localizer
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.sin

/** The tint of the title screen */
val TITLE_TINT = Color(0.45f, 0.38f, 0.92f)

// MARK: - Aurora background

/**
 * A slowly moving gradient background – the counterpart of the mesh gradient on iOS.
 * Dark: the tint mixed towards black; light: soft pastel shades of the same tint.
 */
@Composable
fun AuroraBackground(tint: Color, paused: Boolean = false, modifier: Modifier = Modifier) {
    val dark = LocalDarkTheme.current
    val time = rememberInfiniteTransition(label = "aurora")
    val phase by time.animateFloat(0f, (2 * Math.PI).toFloat(),
        infiniteRepeatable(tween(18_000, easing = LinearEasing)), label = "phase")
    val t = if (paused) 0f else phase

    Canvas(modifier.fillMaxSize()) {
        val base = if (dark) lerp(tint, Color.Black, 0.85f) else lerp(tint, Color.White, 0.92f)
        drawRect(base)
        // Three soft lights drifting slowly, like the inner points of the mesh on iOS
        val lights = if (dark) {
            listOf(lerp(tint, Color.White, 0.05f) to 0.75f, lerp(tint, Color.Black, 0.40f) to 0.6f, lerp(tint, Color.Black, 0.55f) to 0.5f)
        } else {
            listOf(lerp(tint, Color.White, 0.45f) to 0.8f, lerp(tint, Color.White, 0.62f) to 0.7f, lerp(tint, Color.White, 0.72f) to 0.6f)
        }
        val centers = listOf(
            Offset(0.5f + 0.10f * sin(t), 0.5f + 0.10f * cos(t * 0.8f)),
            Offset(0.15f + 0.08f * cos(t * 1.1f), 0.35f + 0.10f * sin(t * 0.9f)),
            Offset(0.85f + 0.08f * sin(t * 0.7f), 0.7f + 0.10f * cos(t * 1.2f)),
        )
        lights.zip(centers).forEach { (light, center) ->
            val (color, alpha) = light
            val c = Offset(center.x * size.width, center.y * size.height)
            drawCircle(Brush.radialGradient(listOf(color.copy(alpha = alpha), color.copy(alpha = 0f)), c, size.maxDimension * 0.6f),
                radius = size.maxDimension * 0.6f, center = c)
        }
    }
}

// MARK: - Cross

/** Latin cross: the horizontal beam at about 30% of the height, shorter than the vertical one */
private fun latinCross(size: Size, thickness: Float = 0.2f): List<Pair<Offset, Size>> {
    val t = size.width * thickness
    val crossbarY = size.height * 0.3f
    return listOf(
        Offset(size.width / 2 - t / 2, 0f) to Size(t, size.height),
        Offset(0f, crossbarY - t / 2) to Size(size.width, t),
    )
}

/** Colors of the cross and the app name: white in dark mode, a deep shade of the tint in light mode */
fun crossColors(tint: Color, dark: Boolean): List<Color> =
    if (dark) listOf(Color.White, Color.White.copy(alpha = 0.82f)) else listOf(lerp(tint, Color.Black, 0.25f), lerp(tint, Color.Black, 0.45f))

/**
 * The cross with its glow. `beat` (0…1) adds a heartbeat glow on top: a double pulse
 * (“lub-dub”) followed by a rest, like on iOS.
 */
@Composable
fun GlowingCross(tint: Color, width: Dp, height: Dp, glow: Dp, heartbeat: Boolean, modifier: Modifier = Modifier) {
    val dark = LocalDarkTheme.current
    val colors = crossColors(tint, dark)
    val beat by rememberInfiniteTransition(label = "heartbeat").animateFloat(
        initialValue = 0f, targetValue = 0f,
        animationSpec = infiniteRepeatable(keyframes {
            durationMillis = 4200
            0f at 0
            1f at 180 using FastOutSlowInEasing
            0.35f at 420
            0.85f at 600 using FastOutSlowInEasing
            0f at 1500
            0f at 4200
        }),
        label = "beat",
    )
    Canvas(modifier.size(width, height)) {
        val parts = latinCross(size)
        val corner = CornerRadius(size.width * 0.04f)
        // The steady glow and the heartbeat: blurred silhouettes of the cross behind it
        glowLayer(parts, corner, tint.copy(alpha = 0.9f), glow.toPx())
        if (heartbeat && beat > 0f) glowLayer(parts, corner, tint.copy(alpha = 0.8f * beat), glow.toPx() * 1.9f)
        if (dark) glowLayer(parts, corner, Color.White.copy(alpha = 0.35f), glow.toPx() * 0.3f)
        val brush = Brush.verticalGradient(colors)
        parts.forEach { (offset, partSize) -> drawRoundRect(brush, offset, partSize, corner) }
    }
}

private fun DrawScope.glowLayer(parts: List<Pair<Offset, Size>>, corner: CornerRadius, color: Color, radius: Float) {
    drawIntoCanvas { canvas ->
        val paint = android.graphics.Paint().apply {
            isAntiAlias = true
            this.color = color.toArgb()
            maskFilter = BlurMaskFilter(radius.coerceAtLeast(1f), BlurMaskFilter.Blur.NORMAL)
        }
        parts.forEach { (offset, partSize) ->
            canvas.nativeCanvas.drawRoundRect(offset.x, offset.y, offset.x + partSize.width, offset.y + partSize.height,
                corner.x, corner.y, paint)
        }
    }
}

/** The app name with the same colors as the cross */
@Composable
fun AppName(tint: Color, size: Int, tracking: Float, modifier: Modifier = Modifier) {
    val dark = LocalDarkTheme.current
    Text(
        "Pray",
        modifier = modifier,
        style = TextStyle(
            brush = Brush.verticalGradient(crossColors(tint, dark)),
            fontSize = size.sp,
            fontWeight = FontWeight.Medium,
            letterSpacing = tracking.sp,
            shadow = androidx.compose.ui.graphics.Shadow(tint.copy(alpha = 0.9f), blurRadius = size * 0.9f),
        ),
    )
}

// MARK: - Title screen

/** The “Pray” title screen – swiping in any direction reveals the home screen */
@Composable
fun TitleScreen(loc: Localizer, onContinue: () -> Unit) {
    val scope = rememberCoroutineScope()
    val offset = remember { Animatable(Offset.Zero, Offset.VectorConverter) }
    val appear = remember { Animatable(0f) }
    var leaving by remember { mutableStateOf(false) }
    val screen = LocalConfiguration.current
    val pulse by rememberInfiniteTransition(label = "hint").animateFloat(0f, 1f,
        infiniteRepeatable(tween(1400, easing = FastOutSlowInEasing), RepeatMode.Reverse), label = "pulse")

    LaunchedEffect(Unit) { appear.animateTo(1f, spring(dampingRatio = 0.6f, stiffness = 120f)) }

    /** 0…1 – how far the finger has moved */
    val progress = (hypot(offset.value.x, offset.value.y) / 600f).coerceIn(0f, 1f)

    Box(
        Modifier
            .fillMaxSize()
            .pointerInput(Unit) {
                detectDragGestures(
                    onDrag = { change, amount ->
                        change.consume()
                        if (!leaving) scope.launch { offset.snapTo(offset.value + amount) }
                    },
                    onDragEnd = {
                        val distance = hypot(offset.value.x, offset.value.y)
                        scope.launch {
                            if (distance > 250f) {
                                // Slides away in the direction of the swipe
                                leaving = true
                                val scale = (screen.screenHeightDp * 4f) / distance.coerceAtLeast(1f)
                                offset.animateTo(offset.value * scale, tween(450))
                                onContinue()
                            } else {
                                offset.animateTo(Offset.Zero, spring())
                            }
                        }
                    },
                )
            },
    ) {
        AuroraBackground(TITLE_TINT, paused = offset.value != Offset.Zero)
        Column(
            Modifier
                .fillMaxSize()
                .graphicsLayer {
                    // The content follows the finger, shrinks slightly and fades
                    translationX = offset.value.x * 0.35f
                    translationY = offset.value.y * 0.35f
                    val scale = 1f - progress * 0.08f
                    scaleX = scale
                    scaleY = scale
                    alpha = 1f - progress * 0.6f
                }
                .navigationBarsPadding(),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Spacer(Modifier.weight(1f))
            GlowingCross(TITLE_TINT, 80.dp, 140.dp, glow = 22.dp, heartbeat = offset.value == Offset.Zero,
                modifier = Modifier.graphicsLayer {
                    val scale = 0.7f + 0.3f * appear.value
                    scaleX = scale
                    scaleY = scale
                    alpha = appear.value.coerceIn(0f, 1f)
                })
            AppName(TITLE_TINT, 56, 4f, Modifier
                .padding(top = 36.dp)
                .graphicsLayer {
                    alpha = appear.value.coerceIn(0f, 1f)
                    translationY = (1f - appear.value) * 60f
                })
            Spacer(Modifier.weight(1f))
            Row(
                Modifier
                    .padding(bottom = 48.dp)
                    .alpha(appear.value.coerceIn(0f, 1f))
                    .background(MaterialTheme.colorScheme.surface.copy(alpha = 0.55f), CircleShape)
                    .padding(horizontal = 20.dp, vertical = 12.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Icon(Icons.AutoMirrored.Filled.KeyboardArrowLeft, contentDescription = null,
                    modifier = Modifier.graphicsLayer { translationX = -pulse * 10f })
                Text(loc.string("ui_swipe_hint"), style = MaterialTheme.typography.titleSmall)
                Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null,
                    modifier = Modifier.graphicsLayer { translationX = pulse * 10f })
            }
        }
    }
}
