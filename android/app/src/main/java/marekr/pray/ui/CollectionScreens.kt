package marekr.pray.ui

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.systemBarsPadding
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.GridItemSpan
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.AutoStories
import androidx.compose.material.icons.filled.Book
import androidx.compose.material.icons.filled.CalendarMonth
import androidx.compose.material.icons.filled.Collections
import androidx.compose.material.icons.filled.Groups
import androidx.compose.material.icons.filled.Key
import androidx.compose.material.icons.filled.Share
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.filled.VolunteerActivism
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import marekr.pray.AppLanguage
import marekr.pray.AppState
import marekr.pray.Card
import marekr.pray.CardCategory
import marekr.pray.Localizer
import marekr.pray.SystemAccessibility
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle
import java.util.Locale
import kotlin.math.cos
import kotlin.math.sin

val COLLECTION_TINT = Color(0.85f, 0.65f, 0.25f)

val CardCategory.icon: ImageVector
    get() = when (this) {
        CardCategory.SAINTS -> Icons.Filled.Collections
        CardCategory.BIBLE_PEOPLE -> Icons.Filled.Groups
        CardCategory.BIBLE_EVENTS -> Icons.Filled.AutoStories
        CardCategory.POPES -> Icons.Filled.Key
    }

/** "8 grudnia" – the day and month in the app language (Latin – numeric) */
private fun Localizer.dayMonth(date: LocalDate): String {
    if (language == AppLanguage.LATIN) return date.format(DateTimeFormatter.ofPattern("dd.MM."))
    val locale = Locale.forLanguageTag(language.code)
    return date.format(DateTimeFormatter.ofPattern(android.text.format.DateFormat.getBestDateTimePattern(locale, "dMMMM"), locale))
}

/** Under the name: the years of a saint, the place in the Bible, the number of a pope */
private fun Card.subtitle(language: AppLanguage): String =
    if (category == CardCategory.SAINTS) years else line(language)

// MARK: - The collection on Home

/** The collection of cards: how many are collected, with the three newest */
@Composable
fun CollectionRow(loc: Localizer, app: AppState, onClick: () -> Unit) {
    val recent = app.cardUnlocks.entries.sortedByDescending { it.value }.take(3)
        .mapNotNull { entry -> app.cards.firstOrNull { it.id == entry.key } }
    GlassCard(Modifier.fillMaxWidth(), onClick = onClick) {
        Row(Modifier.padding(18.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(52.dp).background(COLLECTION_TINT.copy(alpha = 0.55f), CircleShape), contentAlignment = Alignment.Center) {
                Icon(Icons.Filled.Collections, contentDescription = null)
            }
            Column(Modifier.padding(start = 14.dp).weight(1f)) {
                Text(loc.string("ui_collection"), style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
                Text("${loc.string("ui_unlocked")}: ${app.cardUnlocks.size} / ${app.cards.size}",
                    style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.75f))
            }
            Row(horizontalArrangement = Arrangement.spacedBy((-10).dp)) { recent.forEach { CardThumbnail(it) } }
            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null,
                tint = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.6f))
        }
    }
}

// MARK: - All the albums

@Composable
fun CollectionScreen(loc: Localizer, app: AppState, onBack: () -> Unit, onOpen: (CardCategory) -> Unit) {
    TintedScreen(COLLECTION_TINT, onBack) { modifier ->
        Column(
            modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 16.dp).padding(bottom = 30.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Text(loc.string("ui_collection"), style = MaterialTheme.typography.headlineMedium, fontWeight = FontWeight.Bold)
            GlassCard(Modifier.fillMaxWidth()) {
                Column(Modifier.padding(16.dp), horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Text("${loc.string("ui_unlocked")}: ${app.cardUnlocks.size} / ${app.cards.size}",
                        style = MaterialTheme.typography.titleSmall)
                    LinearProgressIndicator(progress = { app.cardUnlocks.size.toFloat() / maxOf(app.cards.size, 1) },
                        modifier = Modifier.fillMaxWidth(), color = Color(0.95f, 0.74f, 0.30f))
                    Text(loc.string("ui_collection_hint"), style = MaterialTheme.typography.bodySmall, textAlign = TextAlign.Center,
                        color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.7f))
                }
            }
            CardCategory.entries.forEach { category ->
                val cards = app.cards.filter { it.category == category }
                val collected = cards.filter { it.id in app.cardUnlocks }
                val recent = collected.sortedByDescending { app.cardUnlocks[it.id] ?: 0L }.take(3)
                GlassCard(Modifier.fillMaxWidth(), onClick = { onOpen(category) }) {
                    Row(Modifier.padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
                        Box(Modifier.size(46.dp).background(category.tint.copy(alpha = 0.55f), CircleShape),
                            contentAlignment = Alignment.Center) { Icon(category.icon, null) }
                        Column(Modifier.padding(start = 14.dp).weight(1f), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                            Text(loc.string(category.titleKey), style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
                            LinearProgressIndicator(progress = { collected.size.toFloat() / maxOf(cards.size, 1) },
                                modifier = Modifier.fillMaxWidth(), color = category.tint)
                            Text("${collected.size} / ${cards.size}", style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.75f))
                        }
                        Row(Modifier.padding(start = 8.dp), horizontalArrangement = Arrangement.spacedBy((-10).dp)) {
                            recent.forEach { CardThumbnail(it) }
                        }
                        Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null,
                            tint = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.6f))
                    }
                }
            }
        }
    }
}

// MARK: - One album

/** One album: the collected cards in color, the others as question marks */
@Composable
fun CardsScreen(loc: Localizer, app: AppState, category: CardCategory, onBack: () -> Unit, onOpen: (String) -> Unit) {
    val cards = remember(category) { app.cards.filter { it.category == category } }
    val collected = cards.count { it.id in app.cardUnlocks }
    TintedScreen(category.tint, onBack) { modifier ->
        LazyVerticalGrid(
            columns = GridCells.Adaptive(104.dp),
            modifier = modifier.fillMaxSize().padding(horizontal = 16.dp),
            horizontalArrangement = Arrangement.spacedBy(12.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            item(span = { GridItemSpan(maxLineSpan) }) {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Text(loc.string(category.titleKey), style = MaterialTheme.typography.headlineMedium, fontWeight = FontWeight.Bold)
                    GlassCard(Modifier.fillMaxWidth()) {
                        Column(Modifier.padding(16.dp), horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.spacedBy(6.dp)) {
                            Text("${loc.string("ui_unlocked")}: $collected / ${cards.size}", style = MaterialTheme.typography.titleSmall)
                            LinearProgressIndicator(progress = { collected.toFloat() / maxOf(cards.size, 1) },
                                modifier = Modifier.fillMaxWidth(), color = category.tint)
                        }
                    }
                }
            }
            items(cards, key = { it.id }) { card ->
                val locked = card.id !in app.cardUnlocks
                // A hidden card shows only where it belongs: the memorial of a saint, the book of the Bible, the number of a pope
                val label = if (locked) card.feastDate()?.let { loc.dayMonth(it) } ?: card.line(loc.language) else card.name(loc.language)
                Column(
                    Modifier
                        .then(if (locked) Modifier else Modifier.clickable { onOpen(card.id) })
                        .semantics(mergeDescendants = true) {
                            contentDescription = if (locked) "${loc.string("ui_saint_locked")} – $label" else label
                        },
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    StainedGlassWindow(card, Modifier.fillMaxWidth().aspectRatio(0.8f), locked = locked)
                    Text(label, style = MaterialTheme.typography.labelSmall, fontWeight = if (locked) FontWeight.Normal else FontWeight.SemiBold,
                        textAlign = TextAlign.Center, maxLines = 3,
                        color = MaterialTheme.colorScheme.onSurface.copy(alpha = if (locked) 0.6f else 1f))
                }
            }
            item(span = { GridItemSpan(maxLineSpan) }) { Box(Modifier.padding(bottom = 30.dp)) }
        }
    }
}

// MARK: - One card

@Composable
fun CardDetailScreen(loc: Localizer, app: AppState, card: Card, onBack: () -> Unit) {
    val language = loc.language
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val shareLayer = rememberShareCardLayer {
        ShareCard(CardIcons.icon(card.picture.main), card.tint, card.name(language), card.subtitle(language), "Pray")
    }
    TintedScreen(card.tint, onBack, actions = {
        IconButton(onClick = { scope.launch { shareCard(context, shareLayer, "${card.name(language)} – ${card.bio(language)}") } }) {
            Icon(Icons.Filled.Share, contentDescription = loc.string("ui_share"))
        }
    }) { modifier ->
        Column(
            modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp).padding(bottom = 30.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            StainedGlassWindow(card, Modifier.size(220.dp, 275.dp))
            Text(card.name(language), style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold, textAlign = TextAlign.Center)
            card.subtitle(language).takeIf { it.isNotEmpty() }?.let {
                Text(it, style = MaterialTheme.typography.bodyMedium, textAlign = TextAlign.Center,
                    color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.7f))
            }
            GlassCard(Modifier.fillMaxWidth()) {
                Column(Modifier.padding(18.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    when (card.category) {
                        CardCategory.SAINTS -> {
                            card.feastDate()?.let { InfoLine(Icons.Filled.CalendarMonth, "${loc.string("ui_saint_feast")}: ${loc.dayMonth(it)}") }
                            InfoLine(Icons.Filled.VolunteerActivism, "${loc.string("ui_saint_patron")}: ${card.line(language)}")
                        }
                        CardCategory.POPES -> InfoLine(Icons.Filled.CalendarMonth, "${loc.string("ui_pontificate")}: ${card.years}")
                        else -> InfoLine(Icons.Filled.Book, card.line(language))
                    }
                    Text(card.bio(language), style = MaterialTheme.typography.bodyLarge)
                    app.cardUnlocks[card.id]?.let { millis ->
                        val date = Instant.ofEpochMilli(millis).atZone(ZoneId.systemDefault()).toLocalDate()
                        Text("${loc.string("ui_saint_collected")}: ${loc.format(date, FormatStyle.LONG)}",
                            style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.7f))
                    }
                }
            }
        }
    }
}

@Composable
private fun InfoLine(icon: ImageVector, text: String) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        Icon(icon, contentDescription = null, modifier = Modifier.size(20.dp))
        Text(text, style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.SemiBold)
    }
}

// MARK: - Revealing new cards

/**
 * When a prayer brings new cards, they are revealed one after another: the back of the card,
 * a turn, a flash of the golden halo with sparks, then the card's name. With animations
 * removed in the system settings the card simply fades in.
 */
@Composable
fun CardReveal(loc: Localizer, app: AppState, hapticsOn: Boolean, onOpen: (String) -> Unit) {
    val id = app.newCards.firstOrNull() ?: return
    val card = app.cards.firstOrNull { it.id == id } ?: run { app.dismissFirstCard(); return }
    val context = LocalContext.current
    val haptics = LocalHapticFeedback.current
    val angle = remember(id) { Animatable(0f) }
    val revealed = remember(id) { Animatable(0f) }
    val burst = remember(id) { Animatable(0f) }

    LaunchedEffect(id) {
        delay(450)
        if (SystemAccessibility.animationsOff(context)) {
            angle.snapTo(180f)
            revealed.animateTo(1f, tween(400))
        } else {
            launch { angle.animateTo(180f, spring(dampingRatio = 0.75f, stiffness = Spring.StiffnessVeryLow)) }
            delay(380)
            launch { revealed.animateTo(1f, tween(350, easing = FastOutSlowInEasing)) }
            burst.animateTo(1f, tween(1100, easing = FastOutSlowInEasing))
        }
    }
    LaunchedEffect(revealed.value >= 1f) {
        if (revealed.value >= 1f && hapticsOn) haptics.performHapticFeedback(HapticFeedbackType.Confirm)
    }

    Box(
        Modifier.fillMaxSize().background(Color.Black.copy(alpha = 0.7f))
            .clickable(interactionSource = remember { MutableInteractionSource() }, indication = null) { app.dismissFirstCard() },
        contentAlignment = Alignment.Center,
    ) {
        Column(
            Modifier.systemBarsPadding().padding(16.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(22.dp),
        ) {
            Text("${loc.string("ui_card_new")} · ${loc.string(card.category.titleKey)}", style = MaterialTheme.typography.titleMedium,
                color = Color.White.copy(alpha = 0.9f))
            Box(Modifier.size(380.dp, 320.dp), contentAlignment = Alignment.Center) {
                // Sparks flying out when the card turns
                repeat(14) { index ->
                    val direction = index / 14.0 * 2 * Math.PI
                    Icon(Icons.Filled.Star, contentDescription = null, tint = Color(1f, 0.85f, 0.45f),
                        modifier = Modifier
                            .size(if (index % 2 == 0) 14.dp else 9.dp)
                            .offset((cos(direction) * 170 * burst.value).dp, (sin(direction) * 210 * burst.value).dp)
                            .alpha(if (burst.value > 0f) 1f - burst.value else revealed.value)
                            .scale(1.2f - 0.8f * burst.value))
                }
                // The golden glow behind the card
                Box(Modifier.size(380.dp).scale(0.3f + 0.7f * revealed.value).alpha(revealed.value)
                    .background(Brush.radialGradient(listOf(Color(1f, 0.85f, 0.45f).copy(alpha = 0.8f), Color.Transparent)), CircleShape))
                // The card turning over: the back until it stands edgewise, then the front
                val showsFront = angle.value >= 90f
                Box(Modifier.size(220.dp, 285.dp).graphicsLayer {
                    rotationY = if (showsFront) angle.value - 180f else angle.value
                    cameraDistance = 12f * density
                }) {
                    StainedGlassWindow(if (showsFront) card else null, Modifier.fillMaxSize(), locked = !showsFront)
                }
            }
            Column(Modifier.alpha(revealed.value).offset(y = (12 * (1 - revealed.value)).dp).padding(horizontal = 24.dp),
                horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Text(card.name(loc.language), style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold,
                    color = Color.White, textAlign = TextAlign.Center)
                card.subtitle(loc.language).takeIf { it.isNotEmpty() }?.let {
                    Text(it, style = MaterialTheme.typography.bodyMedium, color = Color.White.copy(alpha = 0.75f), textAlign = TextAlign.Center)
                }
            }
            Row(Modifier.alpha(revealed.value), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                Button(onClick = { onOpen(id); app.dismissFirstCard() },
                    colors = ButtonDefaults.buttonColors(containerColor = card.tint, contentColor = Color.White)) {
                    Text(loc.string("ui_card_open"))
                }
                FilledTonalButton(onClick = { app.dismissFirstCard() }) {
                    Text(if (app.newCards.size > 1) "${loc.string("ui_next")} (${app.newCards.size - 1})" else loc.string("ui_done"))
                }
            }
        }
    }
}
