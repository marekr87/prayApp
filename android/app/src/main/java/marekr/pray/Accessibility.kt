package marekr.pray

import android.content.Context
import android.provider.Settings as SystemSettings
import androidx.compose.runtime.Composable
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.isSpecified

/**
 * Accessibility settings of the app – on top of the system ones (font size, TalkBack, Remove animations,
 * High contrast text), which the app follows by itself. The same as Accessibility.swift on iOS.
 */
object AccessibilityKeys {
    /** The size of the prayer texts, relative to the system text size (1 = as the system) */
    const val TEXT_SCALE = "a11y.textScale"
    /** A plain, high-contrast background without the moving colors and the glass */
    const val READING_MODE = "a11y.readingMode"
    const val BOLD_TEXT = "a11y.boldText"
    /** A tap on the prayer text goes to the next step */
    const val TAP_TO_ADVANCE = "a11y.tapToAdvance"
    /** The speed of reading aloud, relative to the calm default */
    const val SPEECH_RATE = "a11y.speechRate"
    /** Reading aloud starts as soon as a prayer opens */
    const val AUTO_READ = "a11y.autoRead"

    val ALL = listOf(TEXT_SCALE, READING_MODE, BOLD_TEXT, TAP_TO_ADVANCE, SPEECH_RATE, AUTO_READ)

    val TEXT_SCALE_RANGE = 0.85f..2.0f
    val SPEECH_RATE_RANGE = 0.5f..1.5f
}

/** The size and weight of the prayer text, given to the prayer screen */
data class PrayerText(val scale: Float = 1f, val bold: Boolean = false)

val LocalPrayerText = compositionLocalOf { PrayerText() }

/** In the reading mode backgrounds are plain and cards solid (only on the prayer screen) */
val LocalReadingMode = compositionLocalOf { false }

/** A prayer text style: the chosen size and, when chosen, bold */
@Composable
fun prayerStyle(base: TextStyle, weight: FontWeight = FontWeight.Normal): TextStyle {
    val text = LocalPrayerText.current
    return base.copy(
        fontSize = if (base.fontSize.isSpecified) base.fontSize * text.scale else base.fontSize,
        lineHeight = if (base.lineHeight.isSpecified) base.lineHeight * text.scale else base.lineHeight,
        fontWeight = if (text.bold) bolder(weight) else weight,
    )
}

/** Regular becomes semibold, semibold becomes bold … */
fun bolder(weight: FontWeight): FontWeight = when {
    weight.weight < FontWeight.SemiBold.weight -> FontWeight.SemiBold
    weight.weight < FontWeight.Bold.weight -> FontWeight.Bold
    else -> FontWeight.ExtraBold
}

object SystemAccessibility {
    /** "Remove animations" in the system settings – the moving background stays still */
    fun animationsOff(context: Context): Boolean =
        runCatching { SystemSettings.Global.getFloat(context.contentResolver, SystemSettings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f }
            .getOrDefault(false)

    /** "High contrast text" in the system settings works like the reading mode */
    fun highContrastText(context: Context): Boolean =
        runCatching { SystemSettings.Secure.getInt(context.contentResolver, "high_text_contrast_enabled", 0) == 1 }
            .getOrDefault(false)
}

@Composable
fun animationsOff(): Boolean = SystemAccessibility.animationsOff(LocalContext.current)
