package marekr.pray.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Share
import androidx.compose.material.icons.filled.Verified
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import marekr.pray.AppState
import marekr.pray.Localizer
import marekr.pray.PompeianProgress
import marekr.pray.PrayerCompletion
import marekr.pray.SessionInfo
import java.time.format.FormatStyle

// MARK: - Summary texts

/** Title: “Prayer completed”, “Novena day 12 completed”… */
fun Localizer.completionTitle(completion: PrayerCompletion): String = when (val kind = completion.kind) {
    is PrayerCompletion.Kind.PompeianPart -> string("ui_novena_part_finished")
    is PrayerCompletion.Kind.PompeianDay ->
        if (kind.day >= PompeianProgress.TOTAL_DAYS) string("ui_novena_finished")
        else string("ui_novena_day_finished").replace("%d", kind.day.toString())
    else -> string("ui_prayer_finished")
}

/** Subtitle: the prayer name, for the novena also the day and part */
fun Localizer.completionSubtitle(completion: PrayerCompletion): String = when (val kind = completion.kind) {
    is PrayerCompletion.Kind.PompeianPart -> {
        val parts = string("ui_parts_today").replace("%d", kind.partsDone.toString())
        "${title("text_pompeian")} · ${string(kind.set.titleKey)}\n" +
            "${string("ui_day")} ${kind.day} / ${PompeianProgress.TOTAL_DAYS} · $parts"
    }
    is PrayerCompletion.Kind.PompeianDay -> {
        val phase = string(if (kind.day <= PompeianProgress.PETITION_DAYS) "ui_petition" else "ui_thanksgiving")
        "${title("text_pompeian")} · ${string("ui_day")} ${kind.day} / ${PompeianProgress.TOTAL_DAYS} · $phase"
    }
    else -> sessionTitle(completion.sessionId)
}

// MARK: - Summary after a finished prayer

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun CompletionSheet(completion: PrayerCompletion, loc: Localizer, app: AppState, onDismiss: () -> Unit) {
    val isNovenaDay = completion.kind is PrayerCompletion.Kind.PompeianDay
    // A whole novena day uses the novena color from the home screen, everything else the prayer color
    val tint = if (isNovenaDay) SessionInfo.POMPEIAN_TINT else SessionInfo.tint(completion.sessionId)
    val icon = if (isNovenaDay) Icons.Filled.Verified else PrayIcons.session(completion.sessionId)
    val title = loc.completionTitle(completion)
    val subtitle = loc.completionSubtitle(completion)
    val date = formatDay(loc, completion.date, FormatStyle.LONG)
    val context = LocalContext.current

    ModalBottomSheet(onDismissRequest = onDismiss) {
        Column(
            Modifier.fillMaxWidth().padding(24.dp).navigationBarsPadding(),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Box(Modifier.size(104.dp).background(tint.copy(alpha = 0.6f), CircleShape), contentAlignment = Alignment.Center) {
                Icon(icon, contentDescription = null, modifier = Modifier.size(48.dp), tint = Color.White)
            }
            Text(title, style = MaterialTheme.typography.headlineMedium, fontWeight = FontWeight.Bold, textAlign = TextAlign.Center)
            Text(subtitle, style = MaterialTheme.typography.bodyLarge, textAlign = TextAlign.Center,
                color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.85f))
            Text(
                "${loc.string("ui_prayer_days")}: ${app.prayerDays.size} · ${loc.string("ui_streak")}: ${app.streak}",
                style = MaterialTheme.typography.labelLarge,
                modifier = Modifier
                    .background(MaterialTheme.colorScheme.onSurface.copy(alpha = 0.08f), CircleShape)
                    .padding(horizontal = 12.dp, vertical = 5.dp),
            )
            Row(Modifier.padding(top = 8.dp), horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                FilledTonalButton(onClick = onDismiss, modifier = Modifier.weight(1f).height(52.dp)) {
                    Text(loc.string("ui_done"), fontWeight = FontWeight.SemiBold)
                }
                Button(
                    onClick = { share(context, "🙏 $title\n$subtitle\n$date · Pray") },
                    modifier = Modifier.weight(1f).height(52.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = tint, contentColor = Color.White),
                ) {
                    Icon(Icons.Filled.Share, contentDescription = null, modifier = Modifier.size(18.dp))
                    Text(" ${loc.string("ui_share")}", fontWeight = FontWeight.SemiBold)
                }
            }
        }
    }
}
