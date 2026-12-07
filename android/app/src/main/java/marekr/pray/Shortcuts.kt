package marekr.pray

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import androidx.core.content.ContextCompat
import androidx.core.content.pm.ShortcutInfoCompat
import androidx.core.content.pm.ShortcutManagerCompat
import androidx.core.graphics.drawable.IconCompat
import androidx.core.graphics.createBitmap
import java.time.LocalDate

/**
 * Shortcuts on the app icon (touch and hold it) – the Android counterpart of the Siri shortcuts on iOS:
 * the rosary with today's mysteries, the chaplet, the Pompeian novena and the Angelus,
 * in the app language. Set again when the app goes to the background (the language or the day may change).
 */
object Shortcuts {
    fun update(context: Context, loc: Localizer) {
        val today = MysterySet.forDay()
        val easter = Liturgy.isEasterSeason(LocalDate.now())
        val shortcuts = listOf(
            shortcut(context, "rosary", loc.title("text_rosary"), "${loc.title("text_rosary")} · ${loc.string(today.titleKey)}",
                Routes.rosary(today), mysteryIcon(today), today.tint),
            shortcut(context, "chaplet", loc.title("text_chaplet"), loc.title("text_chaplet"),
                Routes.CHAPLET, R.drawable.widget_sorrowful, SessionInfo.CHAPLET_TINT),
            shortcut(context, "pompeian", loc.title("text_pompeian"), loc.title("text_pompeian"),
                Routes.POMPEIAN, R.drawable.widget_calendar, SessionInfo.POMPEIAN_TINT),
            shortcut(context, "angelus", loc.title(if (easter) "text_regina_caeli" else "ui_angelus_reminder"),
                loc.title(if (easter) "text_regina_caeli" else "ui_angelus_reminder"), Routes.ANGELUS, R.drawable.widget_bell, ANGELUS_TINT),
        )
        runCatching { ShortcutManagerCompat.setDynamicShortcuts(context, shortcuts) }
    }

    private fun mysteryIcon(set: MysterySet) = when (set) {
        MysterySet.JOYFULL -> R.drawable.widget_joyful
        MysterySet.LUMINOUS -> R.drawable.widget_luminous
        MysterySet.SORROWFUL -> R.drawable.widget_sorrowful
        MysterySet.GLORIOUS -> R.drawable.widget_glorious
    }

    private fun shortcut(context: Context, id: String, short: String, long: String, route: String, icon: Int, tint: Color) =
        ShortcutInfoCompat.Builder(context, id)
            .setShortLabel(shortLabel(short))
            .setLongLabel(long)
            .setIcon(icon(context, icon, tint))
            .setIntent(Intent(context, MainActivity::class.java).apply {
                action = Intent.ACTION_VIEW
                putExtra(Reminders.EXTRA_ROUTE, route)
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP
            })
            .build()

    /** Launchers show about 25 characters – longer names end at a whole word */
    private fun shortLabel(text: String): String {
        if (text.length <= 25) return text
        var result = ""
        for (word in text.split(" ")) {
            if ((result + " " + word).trim().length > 24) break
            result = (result + " " + word).trim()
        }
        return "$result…"
    }

    /** A round icon in the prayer's color with a white symbol, like the cards in the app */
    private fun icon(context: Context, resource: Int, tint: Color): IconCompat {
        val size = 216 // 108 dp at 2×, the size of an adaptive icon layer
        val bitmap: Bitmap = createBitmap(size, size)
        val canvas = Canvas(bitmap)
        canvas.drawColor(tint.toArgb())
        val symbol = ContextCompat.getDrawable(context, resource)?.mutate()
        if (symbol != null) {
            val glyph = (size * 0.36f).toInt()
            val left = (size - glyph) / 2
            symbol.setBounds(left, left, left + glyph, left + glyph)
            symbol.setTint(android.graphics.Color.WHITE)
            symbol.draw(canvas)
        }
        return IconCompat.createWithAdaptiveBitmap(bitmap)
    }
}
