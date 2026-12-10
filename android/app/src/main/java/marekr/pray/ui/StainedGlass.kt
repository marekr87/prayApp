package marekr.pray.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.DirectionsWalk
import androidx.compose.material.icons.automirrored.filled.LibraryBooks
import androidx.compose.material.icons.filled.AccountBalance
import androidx.compose.material.icons.filled.Air
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.Balance
import androidx.compose.material.icons.filled.Book
import androidx.compose.material.icons.filled.Brightness7
import androidx.compose.material.icons.filled.Cabin
import androidx.compose.material.icons.filled.CalendarMonth
import androidx.compose.material.icons.filled.CardGiftcard
import androidx.compose.material.icons.filled.Circle
import androidx.compose.material.icons.filled.Cloud
import androidx.compose.material.icons.filled.Computer
import androidx.compose.material.icons.filled.Draw
import androidx.compose.material.icons.filled.Eco
import androidx.compose.material.icons.filled.EscalatorWarning
import androidx.compose.material.icons.filled.FamilyRestroom
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.Flag
import androidx.compose.material.icons.filled.Flight
import androidx.compose.material.icons.filled.FlutterDash
import androidx.compose.material.icons.filled.Forum
import androidx.compose.material.icons.filled.Groups
import androidx.compose.material.icons.filled.Handyman
import androidx.compose.material.icons.filled.Hearing
import androidx.compose.material.icons.filled.HistoryEdu
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.HourglassBottom
import androidx.compose.material.icons.filled.Key
import androidx.compose.material.icons.filled.Landscape
import androidx.compose.material.icons.filled.Lightbulb
import androidx.compose.material.icons.filled.LocalFireDepartment
import androidx.compose.material.icons.filled.LocalFlorist
import androidx.compose.material.icons.filled.LocationCity
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material.icons.filled.Looks
import androidx.compose.material.icons.filled.MedicalServices
import androidx.compose.material.icons.filled.MusicNote
import androidx.compose.material.icons.filled.NightsStay
import androidx.compose.material.icons.filled.Notifications
import androidx.compose.material.icons.filled.Palette
import androidx.compose.material.icons.filled.PanTool
import androidx.compose.material.icons.filled.Park
import androidx.compose.material.icons.filled.Pets
import androidx.compose.material.icons.filled.Public
import androidx.compose.material.icons.filled.QuestionMark
import androidx.compose.material.icons.filled.Sailing
import androidx.compose.material.icons.filled.School
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.SentimentSatisfied
import androidx.compose.material.icons.filled.SetMeal
import androidx.compose.material.icons.filled.SettingsInputAntenna
import androidx.compose.material.icons.filled.Shield
import androidx.compose.material.icons.filled.ShoppingBasket
import androidx.compose.material.icons.filled.Spa
import androidx.compose.material.icons.filled.Stairs
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.filled.Tag
import androidx.compose.material.icons.filled.Thunderstorm
import androidx.compose.material.icons.filled.Tv
import androidx.compose.material.icons.filled.Umbrella
import androidx.compose.material.icons.filled.Visibility
import androidx.compose.material.icons.filled.VolunteerActivism
import androidx.compose.material.icons.filled.WaterDrop
import androidx.compose.material.icons.filled.Waves
import androidx.compose.material.icons.filled.WbSunny
import androidx.compose.material.icons.filled.WineBar
import androidx.compose.material.icons.filled.WorkspacePremium
import androidx.compose.material.icons.filled.Workspaces
import androidx.compose.material.icons.filled.NorthEast
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Outline
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import marekr.pray.Card
import marekr.pray.SeededGenerator
import marekr.pray.fnv1a
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

// MARK: - The emblems

/** Material counterparts of the SF Symbols named in the card data (SF Symbols may only be used on Apple platforms) */
object CardIcons {
    fun icon(name: String): ImageVector = when (name) {
        "airplane" -> Icons.Filled.Flight
        "antenna.radiowaves.left.and.right" -> Icons.Filled.SettingsInputAntenna
        "arrow.up.right" -> Icons.Filled.NorthEast
        "basket.fill" -> Icons.Filled.ShoppingBasket
        "bell.fill" -> Icons.Filled.Notifications
        "bird.fill" -> Icons.Filled.FlutterDash
        "book.closed.fill" -> Icons.Filled.Book
        "books.vertical.fill" -> Icons.AutoMirrored.Filled.LibraryBooks
        "bubble.left.and.bubble.right.fill" -> Icons.Filled.Forum
        "building.2.fill" -> Icons.Filled.LocationCity
        "building.columns.fill" -> Icons.Filled.AccountBalance
        "calendar" -> Icons.Filled.CalendarMonth
        "camera.macro" -> Icons.Filled.LocalFlorist
        "circle.fill" -> Icons.Filled.Circle
        "circle.hexagongrid.fill" -> Icons.Filled.Workspaces
        "cloud.bolt.fill" -> Icons.Filled.Thunderstorm
        "cloud.fill" -> Icons.Filled.Cloud
        "cloud.rain.fill" -> Icons.Filled.Umbrella
        "cross.case.fill" -> Icons.Filled.MedicalServices
        "cross.fill" -> PrayIcons.latinCross
        "crown.fill" -> Icons.Filled.WorkspacePremium
        "desktopcomputer" -> Icons.Filled.Computer
        "drop.fill" -> Icons.Filled.WaterDrop
        "ear.fill" -> Icons.Filled.Hearing
        "eye.fill" -> Icons.Filled.Visibility
        "face.smiling" -> Icons.Filled.SentimentSatisfied
        "figure.2.and.child.holdinghands" -> Icons.Filled.FamilyRestroom
        "figure.and.child.holdinghands" -> Icons.Filled.EscalatorWarning
        "figure.walk" -> Icons.AutoMirrored.Filled.DirectionsWalk
        "fish.fill" -> Icons.Filled.SetMeal
        "flag.fill" -> Icons.Filled.Flag
        "flame.fill" -> Icons.Filled.LocalFireDepartment
        "gift.fill" -> Icons.Filled.CardGiftcard
        "globe.americas.fill", "globe.europe.africa.fill" -> Icons.Filled.Public
        "graduationcap.fill" -> Icons.Filled.School
        "hammer.fill" -> Icons.Filled.Handyman
        "hand.raised.fill" -> Icons.Filled.PanTool
        "hands.and.sparkles.fill" -> Icons.Filled.VolunteerActivism
        "heart.fill" -> Icons.Filled.Favorite
        "hourglass" -> Icons.Filled.HourglassBottom
        "house.fill" -> Icons.Filled.Home
        "key.fill" -> Icons.Filled.Key
        "laurel.leading" -> Icons.Filled.Spa
        "leaf.fill" -> Icons.Filled.Eco
        "lightbulb.fill" -> Icons.Filled.Lightbulb
        "lizard.fill", "pawprint.fill" -> Icons.Filled.Pets
        "lock.fill" -> Icons.Filled.Lock
        "magnifyingglass" -> Icons.Filled.Search
        "moon.stars.fill" -> Icons.Filled.NightsStay
        "mountain.2.fill" -> Icons.Filled.Landscape
        "music.note" -> Icons.Filled.MusicNote
        "number" -> Icons.Filled.Tag
        "paintpalette.fill" -> Icons.Filled.Palette
        "pencil.and.scribble" -> Icons.Filled.Draw
        "person.3.fill" -> Icons.Filled.Groups
        "rainbow" -> Icons.Filled.Looks
        "rays" -> Icons.Filled.Brightness7
        "sailboat.fill" -> Icons.Filled.Sailing
        "scalemass.fill" -> Icons.Filled.Balance
        "scroll.fill" -> Icons.Filled.HistoryEdu
        "shield.lefthalf.filled" -> Icons.Filled.Shield
        "stairs" -> Icons.Filled.Stairs
        "star.fill" -> Icons.Filled.Star
        "sun.max.fill" -> Icons.Filled.WbSunny
        "tent.fill" -> Icons.Filled.Cabin
        "tree.fill" -> Icons.Filled.Park
        "tv.fill" -> Icons.Filled.Tv
        "water.waves" -> Icons.Filled.Waves
        "wind" -> Icons.Filled.Air
        "wineglass.fill" -> Icons.Filled.WineBar
        "questionmark" -> Icons.Filled.QuestionMark
        else -> Icons.Filled.AutoAwesome
    }
}

// MARK: - A stained-glass window

private val LEAD = Color(0.16f, 0.13f, 0.11f)
private val GOLD = Color(1f, 0.85f, 0.45f)

/**
 * The picture of a card, drawn like a church window: a pointed arch of glass panes joined by lead,
 * a scene in the lower part (sea, mountains, a city…), a golden halo with the main emblem and a
 * round medallion with the second motif. The panes are laid out from the card's id, so every
 * window is a little different – and always the same for the same card (as on iOS).
 */
@Composable
fun StainedGlassWindow(card: Card?, modifier: Modifier = Modifier, locked: Boolean = false) {
    val palette = ScenePalette(if (locked) "locked" else card?.picture?.scene ?: "sky",
        if (locked) Color.Gray else card?.tint ?: Color(0.5f, 0.3f, 0.7f))
    BoxWithConstraints(
        modifier
            .clearAndSetSemantics {}
            .background(LEAD, GothicArch)
            .clip(GothicArch),
    ) {
        val side = min(maxWidth.value, maxHeight.value)
        Canvas(Modifier.fillMaxSize()) {
            val random = SeededGenerator(fnv1a(card?.id ?: "locked"))
            drawPanes(palette, random)
            if (!locked) drawScene(card?.picture?.scene, palette, random)
            drawHalo(locked)
        }
        // The emblems
        val mainSize = (side * 0.36f).dp
        Icon(
            CardIcons.icon(if (locked) "questionmark" else card?.picture?.main ?: "sparkles"),
            contentDescription = null,
            tint = Color.White.copy(alpha = if (locked) 0.6f else 1f),
            modifier = Modifier.size(mainSize)
                .offset(x = (maxWidth - mainSize) / 2, y = maxHeight * 0.40f - mainSize / 2),
        )
        if (!locked && card != null) {
            val medal = (side * 0.22f).dp
            Box(
                Modifier.size(medal)
                    .offset(x = (maxWidth - medal) / 2, y = maxHeight * 0.80f - medal / 2)
                    .background(Brush.verticalGradient(listOf(lerp(palette.accent, Color.White, 0.25f), palette.accent)), CircleShape)
                    .border(max(side * 0.02f, 1.2f).dp, LEAD, CircleShape),
            ) {
                Icon(CardIcons.icon(card.picture.second), contentDescription = null, tint = Color.White,
                    modifier = Modifier.size(medal * 0.6f).offset(medal * 0.2f, medal * 0.2f))
            }
        }
        // The lead frame along the arch
        Canvas(Modifier.fillMaxSize()) {
            drawPath(archPath(size), LEAD, style = Stroke(width = max(size.minDimension * 0.035f, 2f)))
        }
    }
}

/** A church window: straight sides and a pointed arch on top */
private fun archPath(size: Size): Path = Path().apply {
    val shoulder = size.width * 0.55f
    moveTo(0f, size.height)
    lineTo(0f, shoulder)
    quadraticTo(0f, size.width * 0.12f, size.width / 2, 0f)
    quadraticTo(size.width, size.width * 0.12f, size.width, shoulder)
    lineTo(size.width, size.height)
    close()
}

val GothicArch: Shape = object : Shape {
    override fun createOutline(size: Size, layoutDirection: LayoutDirection, density: Density) = Outline.Generic(archPath(size))
}

// MARK: Glass

/** Irregular panes: a grid whose corners are nudged a little, each pane a shade of the sky or the ground */
private fun DrawScope.drawPanes(palette: ScenePalette, random: SeededGenerator) {
    val columns = 5
    val rows = 7
    val cellW = size.width / columns
    val cellH = size.height / rows
    val points = Array(rows + 1) { row ->
        Array(columns + 1) { column ->
            val edge = row == 0 || row == rows || column == 0 || column == columns
            val jitterX = if (edge) 0f else (random.unit() - 0.5f) * cellW * 0.6f
            val jitterY = if (edge) 0f else (random.unit() - 0.5f) * cellH * 0.6f
            Offset(column * cellW + jitterX, row * cellH + jitterY)
        }
    }
    val leadWidth = max(size.minDimension * 0.012f, 0.8f)
    for (row in 0 until rows) for (column in 0 until columns) {
        val pane = Path().apply {
            moveTo(points[row][column].x, points[row][column].y)
            lineTo(points[row][column + 1].x, points[row][column + 1].y)
            lineTo(points[row + 1][column + 1].x, points[row + 1][column + 1].y)
            lineTo(points[row + 1][column].x, points[row + 1][column].y)
            close()
        }
        val depth = row.toFloat() / (rows - 1)
        var color = lerp(palette.sky, palette.ground, depth)
        // Now and then a pane of the card's own colour, and every pane a slightly different shade
        if (random.unit() < 0.18f) color = lerp(color, palette.accent, 0.55f)
        val towards = if (random.unit() < 0.5f) Color.White else Color.Black
        color = lerp(color, towards, random.unit() * 0.18f)
        drawPath(pane, color)
        drawPath(pane, LEAD, style = Stroke(leadWidth))
    }
}

// MARK: Scenes

private fun DrawScope.drawScene(scene: String?, palette: ScenePalette, random: SeededGenerator) {
    val w = size.width
    val h = size.height
    val leadWidth = max(min(w, h) * 0.014f, 0.9f)
    fun pane(path: Path, color: Color) {
        drawPath(path, color)
        drawPath(path, LEAD, style = Stroke(leadWidth))
    }
    fun oval(cx: Float, cy: Float, r: Float) = Path().apply {
        addOval(androidx.compose.ui.geometry.Rect(cx - r, cy - r, cx + r, cy + r))
    }
    when (scene) {
        "sea" -> for (band in 0 until 3) {
            val top = h * (0.66f + band * 0.1f)
            val wave = Path().apply {
                moveTo(0f, top)
                for (step in 0..8) {
                    lineTo(w * step / 8, top + sin(step * Math.PI.toFloat() / 2 + band) * h * 0.025f)
                }
                lineTo(w, h); lineTo(0f, h); close()
            }
            pane(wave, lerp(palette.ground, Color.White, 0.25f - band * 0.1f))
        }
        "mountain" -> listOf(Triple(0.25f, 0.52f, 0.55f), Triple(0.7f, 0.46f, 0.6f), Triple(0.5f, 0.6f, 0.5f))
            .forEachIndexed { index, (x, top, width) ->
                val mountain = Path().apply {
                    moveTo(w * (x - width / 1.2f), h); lineTo(w * x, h * top); lineTo(w * (x + width / 1.2f), h); close()
                }
                pane(mountain, lerp(palette.ground, Color.White, 0.12f * index))
            }
        "desert" -> {
            pane(oval(w * 0.76f, h * 0.12f + w * 0.1f, w * 0.1f), Color(1f, 0.8f, 0.35f))
            for (dune in 0 until 2) {
                val top = h * (0.7f + dune * 0.12f)
                val path = Path().apply {
                    moveTo(0f, top + h * 0.05f)
                    quadraticTo(w * (if (dune == 0) 0.3f else 0.7f), top - h * 0.1f, w, top)
                    lineTo(w, h); lineTo(0f, h); close()
                }
                pane(path, lerp(palette.ground, Color.White, if (dune == 0) 0.25f else 0.05f))
            }
        }
        "night" -> {
            repeat(9) {
                val x = w * (0.1f + random.unit() * 0.8f)
                val y = h * (0.12f + random.unit() * 0.5f)
                val r = min(w, h) * (0.012f + random.unit() * 0.012f)
                pane(oval(x, y, r), Color(1f, 0.95f, 0.7f))
            }
            val hills = Path().apply {
                moveTo(0f, h * 0.86f); quadraticTo(w * 0.5f, h * 0.74f, w, h * 0.82f); lineTo(w, h); lineTo(0f, h); close()
            }
            pane(hills, palette.ground)
        }
        "fire" -> for (index in 0 until 5) {
            val x = w * (0.1f + index * 0.2f)
            val height = h * (0.22f + random.unit() * 0.14f)
            val flame = Path().apply {
                moveTo(x - w * 0.11f, h)
                quadraticTo(x - w * 0.12f, h - height * 0.5f, x, h - height)
                quadraticTo(x + w * 0.12f, h - height * 0.5f, x + w * 0.11f, h)
                close()
            }
            pane(flame, if (index % 2 == 0) Color(0.95f, 0.45f, 0.15f) else Color(1f, 0.75f, 0.2f))
        }
        "garden" -> {
            val hill = Path().apply {
                moveTo(0f, h * 0.78f); quadraticTo(w * 0.45f, h * 0.64f, w, h * 0.74f); lineTo(w, h); lineTo(0f, h); close()
            }
            pane(hill, palette.ground)
            repeat(6) {
                val x = w * (0.08f + random.unit() * 0.84f)
                val y = h * (0.8f + random.unit() * 0.14f)
                val colors = listOf(Color(0.9f, 0.3f, 0.4f), Color(1f, 0.85f, 0.3f), Color.White)
                pane(oval(x, y, min(w, h) * 0.03f), colors[(random.next() % 3UL).toInt()])
            }
        }
        "city" -> {
            // A skyline: towers with pointed roofs, domes and houses, each with a lit window
            var x = -w * 0.03f
            var kind = (random.next() % 3UL).toInt()
            while (x < w) {
                val width = w * (0.16f + random.unit() * 0.08f)
                val top = h * (0.64f + random.unit() * 0.12f)
                val building = Path().apply {
                    moveTo(x, h); lineTo(x, top)
                    when (kind % 3) {
                        0 -> { lineTo(x + width / 2, top - h * 0.12f); lineTo(x + width, top) }
                        1 -> quadraticTo(x + width / 2, top - h * 0.11f, x + width, top)
                        else -> { lineTo(x + width / 2, top - h * 0.05f); lineTo(x + width, top) }
                    }
                    lineTo(x + width, h); close()
                }
                pane(building, lerp(palette.ground, Color.White, 0.08f + random.unit() * 0.25f))
                // An arched window
                val windowW = width * 0.3f
                val windowH = h * 0.06f
                val wx = x + (width - windowW) / 2
                val wy = top + h * 0.05f
                val window = Path().apply {
                    moveTo(wx, wy + windowH); lineTo(wx, wy + windowW / 2)
                    quadraticTo(wx + windowW / 2, wy - windowW / 3, wx + windowW, wy + windowW / 2)
                    lineTo(wx + windowW, wy + windowH); close()
                }
                pane(window, Color(1f, 0.85f, 0.45f))
                x += width
                kind += 1 + (random.next() % 2UL).toInt()
            }
        }
        else -> {
            // The open sky: rays from the top and two clouds
            for (ray in 0 until 5) {
                val angle = Math.PI.toFloat() / 2 + (ray - 2) * 0.32f
                val beam = Path().apply {
                    moveTo(w / 2, 0f)
                    lineTo(w / 2 + cos(angle - 0.06f) * h * 1.2f, sin(angle - 0.06f) * h * 1.2f)
                    lineTo(w / 2 + cos(angle + 0.06f) * h * 1.2f, sin(angle + 0.06f) * h * 1.2f)
                    close()
                }
                drawPath(beam, Color.White.copy(alpha = 0.12f))
            }
            for (cloud in 0 until 2) {
                val cx = w * (if (cloud == 0) 0.25f else 0.72f)
                val cy = h * (if (cloud == 0) 0.74f else 0.86f)
                val path = Path().apply {
                    addRoundRect(RoundRect(cx - w * 0.2f, cy - h * 0.05f, cx + w * 0.2f, cy + h * 0.05f, CornerRadius(h * 0.05f)))
                }
                pane(path, Color.White.copy(alpha = 0.85f))
            }
        }
    }
}

/** The golden halo behind the main emblem */
private fun DrawScope.drawHalo(locked: Boolean) {
    val side = size.minDimension
    val center = Offset(size.width / 2, size.height * 0.40f)
    val radius = side * 0.3f
    drawCircle(Brush.radialGradient(listOf(GOLD.copy(alpha = if (locked) 0.15f else 0.6f), GOLD.copy(alpha = 0.08f)), center, radius),
        radius, center)
    drawCircle(GOLD.copy(alpha = if (locked) 0.3f else 0.95f), radius, center, style = Stroke(max(side * 0.025f, 1.5f)))
}

/** The colours of the sky and the ground for each scene, warmed by the card's own colour */
private class ScenePalette(scene: String, tint: Color) {
    val sky: Color
    val ground: Color
    val accent: Color = tint

    init {
        val (s, g) = when (scene) {
            "sea" -> Color(0.55f, 0.75f, 0.9f) to Color(0.12f, 0.32f, 0.55f)
            "fire" -> Color(0.98f, 0.72f, 0.4f) to Color(0.6f, 0.1f, 0.08f)
            "night" -> Color(0.08f, 0.13f, 0.32f) to Color(0.12f, 0.18f, 0.36f)
            "desert" -> Color(0.98f, 0.82f, 0.6f) to Color(0.72f, 0.5f, 0.25f)
            "mountain" -> Color(0.65f, 0.8f, 0.92f) to Color(0.36f, 0.42f, 0.32f)
            "garden" -> Color(0.72f, 0.86f, 0.68f) to Color(0.2f, 0.45f, 0.15f)
            "city" -> Color(0.82f, 0.88f, 0.95f) to Color(0.55f, 0.45f, 0.36f)
            "locked" -> Color(0.62f, 0.62f, 0.62f) to Color(0.38f, 0.38f, 0.38f)
            else -> Color(0.64f, 0.76f, 0.96f) to Color(0.42f, 0.6f, 0.9f)
        }
        sky = lerp(s, tint, 0.35f)
        ground = lerp(g, tint, 0.2f)
    }
}

/** A small card picture for rows (the three newest cards) */
@Composable
fun CardThumbnail(card: Card) {
    StainedGlassWindow(card, Modifier.size(26.dp, 32.dp).shadow(2.dp, GothicArch))
}
