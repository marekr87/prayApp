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
import android.os.Build
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.remember
import androidx.compose.runtime.staticCompositionLocalOf
import dev.chrisbanes.haze.HazeInput
import androidx.compose.ui.draw.dropShadow
import androidx.compose.ui.graphics.shadow.Shadow
import dev.chrisbanes.haze.HazeState
import dev.chrisbanes.haze.hazeSource
import dev.chrisbanes.haze.rememberHazeState
import dev.chrisbanes.haze.glass.GlassStyle
import dev.chrisbanes.haze.glass.hazeGlass
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.LocalTextStyle
import androidx.compose.material3.ProvideTextStyle
import androidx.compose.material3.Typography
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.remember
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.ColorMatrix
import androidx.compose.ui.graphics.Paint
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import marekr.pray.AppAppearance
import marekr.pray.AppFont
import marekr.pray.AppPalette
import marekr.pray.Settings
import marekr.pray.SessionInfo
import marekr.pray.LocalReadingMode
import marekr.pray.animationsOff

/** Whether the app is drawn dark – the chosen appearance, or the system setting */
val LocalDarkTheme = staticCompositionLocalOf { false }

/**
 * Grayscale palette like on iOS – the color comes from the tint of each prayer.
 * Applies the chosen appearance, font and color palette.
 */
@Composable
fun PrayTheme(settings: Settings, content: @Composable () -> Unit) {
    val dark = when (settings.appearance) {
        AppAppearance.SYSTEM -> isSystemInDarkTheme()
        AppAppearance.LIGHT -> false
        AppAppearance.DARK -> true
    }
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
    val family = when (settings.font) {
        AppFont.SYSTEM -> FontFamily.Default
        AppFont.SERIF -> FontFamily.Serif
        AppFont.MONOSPACED -> FontFamily.Monospace
    }
    val base = Typography()
    val typography = remember(family) {
        fun TextStyle.withFont() = copy(fontFamily = family)
        base.copy(
            displayLarge = base.displayLarge.withFont(), displayMedium = base.displayMedium.withFont(),
            displaySmall = base.displaySmall.withFont(), headlineLarge = base.headlineLarge.withFont(),
            headlineMedium = base.headlineMedium.withFont(), headlineSmall = base.headlineSmall.withFont(),
            titleLarge = base.titleLarge.withFont(), titleMedium = base.titleMedium.withFont(),
            titleSmall = base.titleSmall.withFont(), bodyLarge = base.bodyLarge.withFont(),
            bodyMedium = base.bodyMedium.withFont(), bodySmall = base.bodySmall.withFont(),
            labelLarge = base.labelLarge.withFont(), labelMedium = base.labelMedium.withFont(),
            labelSmall = base.labelSmall.withFont(),
        )
    }
    CompositionLocalProvider(LocalDarkTheme provides dark, LocalPalette provides settings.palette) {
        MaterialTheme(colorScheme = colors, typography = typography) {
            // Text and icons outside of cards follow light/dark too, and text outside of
            // the typography styles (e.g. the app name) uses the chosen font
            CompositionLocalProvider(LocalContentColor provides colors.onBackground) {
                ProvideTextStyle(LocalTextStyle.current.copy(fontFamily = family)) {
                    Box(Modifier.fillMaxSize().paletteFilter(settings.palette, dark)) { content() }
                }
            }
        }
    }
}

/**
 * The grayscale and sand palettes: the whole screen is drawn through a color matrix.
 * Sand maps the gray picture onto a brown-to-sand scale – black becomes the shadow color, white the highlight.
 */
fun Modifier.paletteFilter(palette: AppPalette, dark: Boolean): Modifier {
    if (palette == AppPalette.COLOR) return this
    val (shadow, highlight) = paletteTones(palette, dark)
    val matrix = duotone(shadow, highlight)
    val paint = Paint().apply { colorFilter = ColorFilter.colorMatrix(matrix) }
    return drawWithContent {
        drawIntoCanvas { canvas ->
            canvas.saveLayer(Rect(Offset.Zero, size), paint)
            drawContent()
            canvas.restore()
        }
    }
}

/** The colors black and white turn into in a palette */
fun paletteTones(palette: AppPalette, dark: Boolean): Pair<FloatArray, FloatArray> = when (palette) {
    AppPalette.COLOR, AppPalette.GRAYSCALE -> floatArrayOf(0f, 0f, 0f) to floatArrayOf(1f, 1f, 1f)
    AppPalette.SAND -> if (dark) floatArrayOf(0.13f, 0.085f, 0.05f) to floatArrayOf(1f, 0.975f, 0.92f)
        else floatArrayOf(0.26f, 0.16f, 0.08f) to floatArrayOf(1f, 0.94f, 0.82f)
}

/** Luminance → shadow + (highlight − shadow) × luminance, for each channel */
private fun duotone(shadow: FloatArray, highlight: FloatArray): ColorMatrix {
    val values = FloatArray(20)
    for (c in 0..2) {
        val range = highlight[c] - shadow[c]
        values[c * 5] = 0.299f * range
        values[c * 5 + 1] = 0.587f * range
        values[c * 5 + 2] = 0.114f * range
        values[c * 5 + 4] = shadow[c] * 255f
    }
    values[18] = 1f
    return ColorMatrix(values)
}

/** The background the glass cards of a screen show through (null – no glass, e.g. in the reading mode) */
val LocalGlassSource = staticCompositionLocalOf<HazeState?> { null }

/**
 * Glass like on iOS: the aurora behind blurred and bent at the edges, a light rim all around,
 * lit from above, with a touch of the prayer color. Without glass (older Android, the reading
 * mode) a translucent surface instead.
 */
@Composable
fun GlassSurface(
    modifier: Modifier = Modifier,
    shape: RoundedCornerShape = RoundedCornerShape(28.dp),
    tint: Color? = null,
    onClick: (() -> Unit)? = null,
    content: @Composable () -> Unit,
) {
    val source = LocalGlassSource.current
    val dark = LocalDarkTheme.current
    val glassModifier = if (source != null && !LocalReadingMode.current) {
        val style = remember(tint, dark, shape) {
            if (dark) {
                // Dark: clear glass that keeps the color behind (as iOS), with only a faint light rim
                val glassTint = tint?.copy(alpha = 0.10f) ?: Color.Black.copy(alpha = 0.06f)
                GlassStyle.clear.then {
                    tint(glassTint)
                    shape(shape)
                    edgeOutline(Color.White.copy(alpha = 0.14f), 0.8.dp, topAndBottomStrength = 1f)
                    rimHighlight(0.35f, 1.dp, 0.4f)
                    edgeShadow(Color.Transparent)
                    specularIntensity(0.25f)
                }
            } else {
                val base = Color.White.copy(alpha = 0.32f)
                val glassTint = tint?.let { androidx.compose.ui.graphics.lerp(base, it.copy(alpha = 0.35f), 0.35f) } ?: base
                GlassStyle.regular.then {
                    tint(glassTint)
                    shape(shape)
                    // A light edge instead of the dark Android outline, brightest at the top and bottom
                    edgeOutline(Color.White.copy(alpha = 0.75f), 1.dp, topAndBottomStrength = 1f)
                    rimHighlight(1f, 1.5.dp, 0.5f)
                    edgeShadow(Color.Black.copy(alpha = 0.05f))
                    specularIntensity(0.65f)
                }
            }
        }
        // A soft shadow under the glass, as on iOS
        modifier.dropShadow(shape, Shadow(radius = 14.dp, color = Color.Black.copy(alpha = if (dark) 0.12f else 0.07f),
            offset = androidx.compose.ui.unit.DpOffset(0.dp, 4.dp)))
            .hazeGlass(input = HazeInput.Sources(source), style = style)
    } else {
        val surface = MaterialTheme.colorScheme.surface.copy(alpha = 0.72f)
        modifier.background(tint?.let { androidx.compose.ui.graphics.lerp(surface, it.copy(alpha = 0.72f), 0.18f) } ?: surface, shape)
    }
    val clear = CardDefaults.cardColors(containerColor = Color.Transparent, contentColor = MaterialTheme.colorScheme.onSurface)
    if (onClick != null) {
        Card(onClick = onClick, modifier = glassModifier, shape = shape, colors = clear) { content() }
    } else {
        Card(modifier = glassModifier, shape = shape, colors = clear) { content() }
    }
}

/** Toolbar buttons on a glass capsule, as the bar buttons on iOS */
@Composable
fun GlassButtons(modifier: Modifier = Modifier, content: @Composable androidx.compose.foundation.layout.RowScope.() -> Unit) {
    GlassSurface(modifier, shape = RoundedCornerShape(50)) {
        androidx.compose.foundation.layout.Row(verticalAlignment = androidx.compose.ui.Alignment.CenterVertically, content = content)
    }
}

/** The moving aurora in the prayer color behind a screen */
@Composable
fun TintedBackground(tint: Color = SessionInfo.ROSARY_TINT, content: @Composable BoxScope.() -> Unit) {
    val glass = rememberHazeState()
    Box(Modifier.fillMaxSize()) {
        // The reading mode: a plain background instead of the moving colors
        if (LocalReadingMode.current) {
            Box(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.background))
            content()
        } else {
            // The aurora is what the glass cards blur and bend (Android 12 and newer)
            Box(Modifier.fillMaxSize().hazeSource(glass)) { AuroraBackground(tint, paused = animationsOff()) }
            CompositionLocalProvider(LocalGlassSource provides glass.takeIf { Build.VERSION.SDK_INT >= Build.VERSION_CODES.S }) {
                content()
            }
        }
    }
}

/** Translucent rounded card – the counterpart of the glass cards */
@Composable
fun GlassCard(
    modifier: Modifier = Modifier,
    tint: Color? = null,
    onClick: (() -> Unit)? = null,
    content: @Composable () -> Unit,
) {
    val readingMode = LocalReadingMode.current
    val surface = MaterialTheme.colorScheme.surface.copy(alpha = if (readingMode) 1f else 0.72f)
    val color = if (readingMode) MaterialTheme.colorScheme.surfaceVariant
        else tint?.let { androidx.compose.ui.graphics.lerp(surface, it.copy(alpha = 0.72f), 0.18f) } ?: surface
    val colors = CardDefaults.cardColors(containerColor = color, contentColor = MaterialTheme.colorScheme.onSurface)
    val shape = RoundedCornerShape(28.dp)
    // The reading mode: a solid card with a clear edge
    val border = if (readingMode) androidx.compose.foundation.BorderStroke(1.dp, MaterialTheme.colorScheme.onSurface.copy(alpha = 0.25f)) else null
    if (LocalGlassSource.current != null && !readingMode) {
        GlassSurface(modifier, shape, tint, onClick) { content() }
        return
    }
    if (onClick != null) {
        Card(onClick = onClick, modifier = modifier, shape = shape, colors = colors, border = border) { content() }
    } else {
        Card(modifier = modifier, shape = shape, colors = colors, border = border) { content() }
    }
}
