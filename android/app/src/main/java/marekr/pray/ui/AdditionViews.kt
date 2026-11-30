package marekr.pray.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.EditNote
import androidx.compose.material.icons.filled.Lightbulb
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import marekr.pray.Localizer
import marekr.pray.PrayerSession
import marekr.pray.PrayerStep
import marekr.pray.RosaryAdditions
import marekr.pray.addition
import marekr.pray.includesRest

/**
 * A Hail Mary with the addition on a card of its own between the two parts of the prayer –
 * easier to read than the addition inside the text. In the short form the second part is left out.
 */
@Composable
fun HailMaryWithAddition(
    step: PrayerStep,
    session: PrayerSession,
    loc: Localizer,
    additions: RosaryAdditions,
    seed: Long,
    parts: Pair<String, String>,
    onEdit: () -> Unit,
) {
    val key = step.additionKey ?: return
    val rest = parts.second.takeIf { includesRest(step, session) }
    val partStyle = MaterialTheme.typography.titleLarge.copy(fontWeight = FontWeight.Normal, textAlign = TextAlign.Center,
        lineHeight = MaterialTheme.typography.titleLarge.lineHeight * 1.3)
    val boxModifier = Modifier
        .fillMaxWidth()
        .background(session.tint.copy(alpha = 0.22f), RoundedCornerShape(20.dp))

    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(14.dp)) {
        // At the beginning: for faith, hope and love
        if (RosaryAdditions.isIntro(key)) {
            Text(
                loc.string("ui_additions_intro_${step.beadFilled}"),
                style = MaterialTheme.typography.labelMedium,
                modifier = Modifier
                    .background(session.tint.copy(alpha = 0.3f), CircleShape)
                    .padding(horizontal = 12.dp, vertical = 5.dp),
            )
        }

        Text("${parts.first},", style = partStyle)

        if (session.additionsMode == RosaryAdditions.Mode.OWN && !RosaryAdditions.isIntro(key)) {
            // The own addition: the text written so far, or an invitation to write
            val text = additions.own(key, session.id, seed)
            Row(
                boxModifier.clickable(onClick = onEdit).padding(horizontal = 16.dp, vertical = 14.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    text.ifEmpty { loc.string("ui_additions_placeholder") },
                    style = MaterialTheme.typography.titleLarge,
                    fontWeight = FontWeight.SemiBold,
                    textAlign = TextAlign.Center,
                    color = MaterialTheme.colorScheme.onSurface.copy(alpha = if (text.isEmpty()) 0.55f else 1f),
                    modifier = Modifier.weight(1f),
                )
                Icon(if (text.isEmpty()) Icons.Filled.EditNote else Icons.Filled.Edit, contentDescription = null,
                    tint = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.6f))
            }
        } else {
            additions.addition(step, session, loc, seed)?.let { addition ->
                Text(
                    addition + if (rest == null) "." else "",
                    style = MaterialTheme.typography.titleLarge,
                    fontWeight = FontWeight.SemiBold,
                    textAlign = TextAlign.Center,
                    modifier = boxModifier.padding(horizontal = 16.dp, vertical = 14.dp),
                )
            }
        }

        if (rest != null) Text(rest, style = partStyle)
    }
}

/**
 * The small window for writing an own addition: the end of the first part of the Hail Mary,
 * the field (with the keyboard at once), a hint, and ✕ / ✓.
 */
@Composable
fun AdditionEditor(
    first: String,
    initial: String,
    suggestion: String?,
    tint: Color,
    loc: Localizer,
    onClose: () -> Unit,
    onAccept: (String) -> Unit,
) {
    var text by remember { mutableStateOf(initial) }
    val focus = remember { FocusRequester() }
    // “…the fruit of thy womb, Jesus,” – the last words before the addition
    val words = first.split(" ")
    val lead = (if (words.size > 5) "…" else "") + words.takeLast(5).joinToString(" ") + ","

    Dialog(onDismissRequest = onClose) {
        // Opaque, so the card underneath does not show through
        Card(Modifier.fillMaxWidth().appPalette(), shape = RoundedCornerShape(30.dp),
            colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface)) {
            Column(
                Modifier.padding(20.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(14.dp),
            ) {
                Text(lead, style = MaterialTheme.typography.bodyMedium, textAlign = TextAlign.Center,
                    color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.7f))

                OutlinedTextField(
                    value = text,
                    // Return accepts instead of starting a new line
                    onValueChange = { if ('\n' in it) onAccept(it.replace('\n', ' ')) else text = it },
                    placeholder = { Text(loc.string("ui_additions_placeholder")) },
                    textStyle = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold),
                    minLines = 2,
                    maxLines = 5,
                    keyboardOptions = KeyboardOptions(imeAction = ImeAction.Done),
                    keyboardActions = KeyboardActions(onDone = { onAccept(text) }),
                    modifier = Modifier.fillMaxWidth().focusRequester(focus),
                )

                if (text.isEmpty() && suggestion != null) {
                    TextButton(onClick = { text = suggestion }) {
                        Icon(Icons.Filled.Lightbulb, contentDescription = null, modifier = Modifier.size(18.dp))
                        Text(" ${loc.string("ui_additions_hint")}")
                    }
                }

                Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    FilledTonalButton(onClick = onClose, modifier = Modifier.weight(1f).height(48.dp)) {
                        Icon(Icons.Filled.Close, contentDescription = loc.string("ui_cancel"))
                    }
                    Button(
                        onClick = { onAccept(text) },
                        modifier = Modifier.weight(1f).height(48.dp),
                        colors = ButtonDefaults.buttonColors(containerColor = tint, contentColor = Color.White),
                    ) {
                        Icon(Icons.Filled.Check, contentDescription = loc.string("ui_done"))
                    }
                }
            }
        }
    }
    LaunchedEffect(Unit) { focus.requestFocus() }
}
