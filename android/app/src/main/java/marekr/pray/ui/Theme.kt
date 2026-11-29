package marekr.pray.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import marekr.pray.SessionInfo

/** Grayscale palette like on iOS – the color comes from the tint of each prayer */
@Composable
fun PrayTheme(content: @Composable () -> Unit) {
    val dark = isSystemInDarkTheme()
    val colors = if (dark) {
        darkColorScheme(
            primary = Color.White, onPrimary = Color.Black,
            background = Color(0xFF0B0B10), surface = Color(0xFF16161D),
        )
    } else {
        lightColorScheme(
            primary = Color.Black, onPrimary = Color.White,
            background = Color(0xFFF6F6F9), surface = Color.White,
        )
    }
    MaterialTheme(colorScheme = colors, content = content)
}

/** A soft glow in the prayer color – the counterpart of the moving aurora on iOS */
@Composable
fun TintedBackground(tint: Color = SessionInfo.ROSARY_TINT, content: @Composable BoxScope.() -> Unit) {
    val base = MaterialTheme.colorScheme.background
    val strength = if (isSystemInDarkTheme()) 0.45f else 0.30f
    Box(
        Modifier
            .fillMaxSize()
            .background(base)
            .background(
                Brush.verticalGradient(
                    0f to tint.copy(alpha = strength),
                    0.55f to tint.copy(alpha = strength * 0.25f),
                    1f to Color.Transparent,
                )
            ),
        content = content,
    )
}

/** Translucent rounded card – the counterpart of the glass cards */
@Composable
fun GlassCard(
    modifier: Modifier = Modifier,
    tint: Color? = null,
    onClick: (() -> Unit)? = null,
    content: @Composable () -> Unit,
) {
    val surface = MaterialTheme.colorScheme.surface.copy(alpha = 0.72f)
    val color = tint?.let { androidx.compose.ui.graphics.lerp(surface, it.copy(alpha = 0.72f), 0.18f) } ?: surface
    val colors = CardDefaults.cardColors(containerColor = color)
    val shape = RoundedCornerShape(28.dp)
    if (onClick != null) {
        Card(onClick = onClick, modifier = modifier, shape = shape, colors = colors) { content() }
    } else {
        Card(modifier = modifier, shape = shape, colors = colors) { content() }
    }
}
