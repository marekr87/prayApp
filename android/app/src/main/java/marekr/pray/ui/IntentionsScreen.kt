package marekr.pray.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.automirrored.filled.Undo
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.FavoriteBorder
import androidx.compose.material.icons.filled.MoreVert
import androidx.compose.material.icons.filled.Verified
import androidx.compose.material.icons.filled.VolunteerActivism
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.SwipeToDismissBox
import androidx.compose.material3.SwipeToDismissBoxValue
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberSwipeToDismissBoxState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import kotlinx.coroutines.launch
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import marekr.pray.AppState
import androidx.compose.foundation.combinedClickable
import marekr.pray.intentionShareText
import androidx.compose.material.icons.filled.Share
import marekr.pray.Localizer
import marekr.pray.PrayerIntention
import java.time.Instant
import java.time.ZoneId

val INTENTIONS_TINT = Color(0.90f, 0.42f, 0.52f)

private fun Localizer.day(millis: Long) = format(Instant.ofEpochMilli(millis).atZone(ZoneId.systemDefault()).toLocalDate())

/** A window for writing a new intention or changing one */
@Composable
private fun IntentionTextDialog(loc: Localizer, title: String, initial: String, onDismiss: () -> Unit, onDone: (String) -> Unit) {
    var text by remember { mutableStateOf(initial) }
    PrayAlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(title) },
        text = {
            OutlinedTextField(text, { text = it }, Modifier.fillMaxWidth(), maxLines = 4,
                placeholder = { Text(loc.string("ui_intention_placeholder")) })
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text(loc.string("ui_cancel")) } },
        confirmButton = {
            TextButton(onClick = { onDone(text) }, enabled = text.isNotBlank()) { Text(loc.string("ui_done")) }
        },
    )
}

// MARK: - Choosing the intention while praying

/** A top bar menu in the prayer: the intentions being prayed for, none, or a new one */
@Composable
fun IntentionMenu(loc: Localizer, app: AppState, chosen: String?, onChoose: (String?) -> Unit) {
    var open by remember { mutableStateOf(false) }
    var adding by remember { mutableStateOf(false) }
    val active = app.intentions.filter { it.answered == null }
    Box {
        IconButton(onClick = { open = true }) {
            Icon(if (chosen == null) Icons.Filled.FavoriteBorder else Icons.Filled.Favorite, contentDescription = loc.string("ui_intention"))
        }
        PrayDropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            MenuHeader(loc.string("ui_intention"))
            DropdownMenuItem(
                text = { Text(loc.string("ui_intention_none")) },
                trailingIcon = { if (chosen == null) Icon(Icons.Filled.Check, null) },
                onClick = { onChoose(null); open = false },
            )
            active.forEach { intention ->
                DropdownMenuItem(
                    text = { Text(intention.text, maxLines = 2, overflow = TextOverflow.Ellipsis) },
                    trailingIcon = { if (chosen == intention.id) Icon(Icons.Filled.Check, null) },
                    onClick = { onChoose(intention.id); open = false },
                )
            }
            HorizontalDivider()
            DropdownMenuItem(
                text = { Text(loc.string("ui_intention_add")) },
                leadingIcon = { Icon(Icons.Filled.Add, null) },
                onClick = { open = false; adding = true },
            )
        }
    }
    if (adding) {
        IntentionTextDialog(loc, loc.string("ui_intention_new"), "", onDismiss = { adding = false }) { text ->
            adding = false
            // The new intention is the one this prayer is offered for
            app.addIntention(text)?.let { onChoose(it.id) }
        }
    }
}

/** The chosen intention under the prayer's header */
@Composable
fun ChosenIntentionLabel(loc: Localizer, text: String) {
    Row(
        Modifier
            .padding(horizontal = 20.dp)
            .clip(RoundedCornerShape(50))
            .background(MaterialTheme.colorScheme.surface.copy(alpha = 0.6f))
            .padding(horizontal = 12.dp, vertical = 6.dp)
            .semantics(mergeDescendants = true) { contentDescription = "${loc.string("ui_in_intention")}: $text" },
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        // Only the heart before the words – the intention often starts with "for" itself
        Icon(Icons.Filled.Favorite, contentDescription = null, modifier = Modifier.size(14.dp))
        Text(text, style = MaterialTheme.typography.bodySmall, maxLines = 2, overflow = TextOverflow.Ellipsis,
            color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.8f))
    }
}

// MARK: - Home screen row

/** The user's intentions: how many are being prayed for */
@Composable
fun IntentionsRow(loc: Localizer, app: AppState, onClick: () -> Unit) {
    val active = app.intentions.count { it.answered == null }
    GlassCard(Modifier.fillMaxWidth(), onClick = onClick) {
        Row(Modifier.padding(18.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(52.dp).background(INTENTIONS_TINT.copy(alpha = 0.55f), CircleShape),
                contentAlignment = Alignment.Center) {
                Icon(Icons.Filled.Favorite, contentDescription = null)
            }
            Column(Modifier.padding(start = 14.dp).weight(1f)) {
                Text(loc.string("ui_intentions"), style = MaterialTheme.typography.titleMedium)
                Text(if (active > 0) "${loc.string("ui_intentions_active")}: $active" else loc.string("ui_intentions_home_hint"),
                    style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.75f))
            }
            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null,
                tint = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.6f))
        }
    }
}

// MARK: - The list of intentions

@Composable
fun IntentionsScreen(
    loc: Localizer,
    app: AppState,
    onBack: () -> Unit,
    /** An intention someone asked to pray for (from a link) – offered to be added */
    incoming: String? = null,
) {
    val offered = incoming?.takeIf { text -> app.intentions.none { it.text == text } }
    var adding by remember { mutableStateOf(offered != null) }
    var editing by remember { mutableStateOf<PrayerIntention?>(null) }
    var pendingRemoval by remember { mutableStateOf<PrayerIntention?>(null) }
    val active = app.intentions.filter { it.answered == null }
    val answered = app.intentions.filter { it.answered != null }.sortedByDescending { it.answered }

    TintedScreen(INTENTIONS_TINT, onBack, actions = {
        IconButton(onClick = { adding = true }) { Icon(Icons.Filled.Add, contentDescription = loc.string("ui_intention_add")) }
    }) { modifier ->
        LazyColumn(
            modifier.fillMaxSize().padding(horizontal = 20.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            item {
                Text(loc.string("ui_intentions"), style = MaterialTheme.typography.headlineLarge,
                    modifier = Modifier.padding(bottom = 6.dp))
            }
            item { SectionTitle(loc.string("ui_intentions_active")) }
            if (active.isEmpty()) {
                item {
                    Text(loc.string("ui_intentions_empty"), style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.7f), modifier = Modifier.padding(start = 4.dp))
                }
            }
            items(active, key = { it.id }) { IntentionRow(loc, app, it, { editing = it }, { pendingRemoval = it }) }
            item {
                Text(loc.string("ui_intentions_hint"), style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.7f), modifier = Modifier.padding(horizontal = 4.dp))
            }
            if (answered.isNotEmpty()) {
                item { SectionTitle(loc.string("ui_intentions_answered")) }
                items(answered, key = { it.id }) { IntentionRow(loc, app, it, { editing = it }, { pendingRemoval = it }) }
            }
            item { Box(Modifier.size(30.dp)) }
        }
    }

    if (adding) {
        IntentionTextDialog(loc, loc.string("ui_intention_new"), offered.orEmpty(), onDismiss = { adding = false }) {
            app.addIntention(it)
            adding = false
        }
    }
    editing?.let { intention ->
        IntentionTextDialog(loc, loc.string("ui_intention_edit"), intention.text, onDismiss = { editing = null }) { text ->
            app.updateIntention(intention.id) { it.copy(text = text.trim()) }
            editing = null
        }
    }
    pendingRemoval?.let { intention ->
        PrayAlertDialog(
            onDismissRequest = { pendingRemoval = null },
            title = { Text(loc.string("ui_intention_delete_title")) },
            text = { Text(loc.string("ui_intention_delete_message")) },
            dismissButton = { TextButton(onClick = { pendingRemoval = null }) { Text(loc.string("ui_cancel")) } },
            confirmButton = {
                TextButton(onClick = { app.removeIntention(intention.id); pendingRemoval = null }) {
                    Text(loc.string("ui_intention_delete"), color = MaterialTheme.colorScheme.error)
                }
            },
        )
    }
}

@Composable
private fun SectionTitle(text: String) {
    Text(text, style = MaterialTheme.typography.titleMedium, modifier = Modifier.padding(start = 4.dp, top = 8.dp))
}

/** Answered or prayed for again (as on iOS: swiped to the right) */
private fun toggleAnswered(app: AppState, intention: PrayerIntention) =
    app.updateIntention(intention.id) { it.copy(answered = if (it.answered == null) System.currentTimeMillis() else null) }

/**
 * One intention: tap to change the words, swipe right to mark it answered (or back), swipe left to delete;
 * the same actions are in the menu at the side.
 */
@Composable
private fun IntentionRow(loc: Localizer, app: AppState, intention: PrayerIntention, onEdit: () -> Unit, onDelete: () -> Unit) {
    val isAnswered = intention.answered != null
    val swipe = rememberSwipeToDismissBoxState()
    var menu by remember { mutableStateOf(false) }
    val scope = rememberCoroutineScope()
    val count = app.prayerCount(intention.id)
    val context = androidx.compose.ui.platform.LocalContext.current

    SwipeToDismissBox(
        state = swipe,
        onDismiss = { direction ->
            when (direction) {
                SwipeToDismissBoxValue.StartToEnd -> toggleAnswered(app, intention)
                SwipeToDismissBoxValue.EndToStart -> onDelete()
                SwipeToDismissBoxValue.Settled -> {}
            }
            // The row stays in place – it moves between the sections or waits for the confirmation
            scope.launch { swipe.reset() }
        },
        backgroundContent = {
            // Nothing under the card at rest – it is translucent
            if (swipe.dismissDirection == SwipeToDismissBoxValue.Settled) return@SwipeToDismissBox
            val toEnd = swipe.dismissDirection == SwipeToDismissBoxValue.StartToEnd
            val color = when {
                toEnd -> if (isAnswered) Color(0.95f, 0.60f, 0.20f) else Color(0.30f, 0.68f, 0.40f)
                else -> MaterialTheme.colorScheme.error
            }
            Box(
                Modifier.fillMaxSize().clip(RoundedCornerShape(28.dp)).background(color).padding(horizontal = 24.dp),
                contentAlignment = if (toEnd) Alignment.CenterStart else Alignment.CenterEnd,
            ) {
                Icon(
                    when {
                        !toEnd -> Icons.Filled.Delete
                        isAnswered -> Icons.AutoMirrored.Filled.Undo
                        else -> Icons.Filled.Verified
                    },
                    contentDescription = null, tint = Color.White,
                )
            }
        },
    ) {
        // Tap to change the words; touch and hold for the menu (as on iOS)
        GlassCard(Modifier.fillMaxWidth().clip(RoundedCornerShape(28.dp))
            .combinedClickable(onClick = onEdit, onLongClick = { menu = true })) {
            Row(Modifier.padding(start = 18.dp, top = 12.dp, bottom = 12.dp, end = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text(intention.text, style = MaterialTheme.typography.bodyLarge)
                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
                        val secondary = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.7f)
                        Row(Modifier.semantics(mergeDescendants = true) {
                            contentDescription = "${loc.string("ui_intention_prayers")}: $count"
                        }, verticalAlignment = Alignment.CenterVertically) {
                            Icon(Icons.Filled.VolunteerActivism, null, Modifier.size(14.dp), tint = secondary)
                            Text(" $count", style = MaterialTheme.typography.labelMedium, color = secondary)
                        }
                        if (intention.answered != null) {
                            Icon(Icons.Filled.Verified, null, Modifier.size(14.dp), tint = secondary)
                            Text(loc.day(intention.answered), style = MaterialTheme.typography.labelMedium, color = secondary)
                        } else {
                            Text(loc.day(intention.created), style = MaterialTheme.typography.labelMedium, color = secondary)
                        }
                    }
                }
                Box {
                    IconButton(onClick = { menu = true }) { Icon(Icons.Filled.MoreVert, contentDescription = null) }
                    PrayDropdownMenu(expanded = menu, onDismissRequest = { menu = false }) {
                        DropdownMenuItem(
                            text = { Text(loc.string(if (isAnswered) "ui_intention_mark_active" else "ui_intention_mark_answered")) },
                            leadingIcon = { Icon(if (isAnswered) Icons.AutoMirrored.Filled.Undo else Icons.Filled.Verified, null) },
                            onClick = { menu = false; toggleAnswered(app, intention) },
                        )
                        // Asking family and friends to pray, with a link that adds it to their list
                        DropdownMenuItem(
                            text = { Text(loc.string("ui_intention_share")) },
                            leadingIcon = { Icon(Icons.Filled.Share, null) },
                            onClick = { menu = false; share(context, loc.intentionShareText(intention.text)) },
                        )
                        DropdownMenuItem(
                            text = { Text(loc.string("ui_intention_delete"), color = MaterialTheme.colorScheme.error) },
                            leadingIcon = { Icon(Icons.Filled.Delete, null, tint = MaterialTheme.colorScheme.error) },
                            onClick = { menu = false; onDelete() },
                        )
                    }
                }
            }
        }
    }
}
