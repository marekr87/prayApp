package marekr.pray.ui

import android.content.Context
import android.content.Intent
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.GridItemSpan
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material.icons.filled.Share
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.rememberCoroutineScope
import kotlinx.coroutines.launch
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay
import marekr.pray.Achievement
import marekr.pray.AchievementStatus
import marekr.pray.Achievements
import marekr.pray.AppState
import marekr.pray.Localizer
import marekr.pray.achievementDescription
import marekr.pray.achievementTitle
import java.time.Instant
import java.time.ZoneId
import java.time.format.FormatStyle

private val GOLD = Color(0.95f, 0.74f, 0.30f)

/** All achievements in a grid; tapping one shows its details and sharing */
@Composable
fun AchievementsScreen(loc: Localizer, app: AppState, onBack: () -> Unit) {
    val statuses = Achievements.all.mapNotNull { app.achievements[it.id] }
    val unlocked = statuses.count { it.isUnlocked }
    var selected by remember { mutableStateOf<AchievementStatus?>(null) }

    TintedScreen(GOLD, onBack) { modifier ->
        LazyVerticalGrid(
            columns = GridCells.Adaptive(150.dp),
            modifier = modifier.fillMaxSize(),
            contentPadding = PaddingValues(start = 20.dp, end = 20.dp, bottom = 30.dp),
            horizontalArrangement = Arrangement.spacedBy(14.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            item(span = { GridItemSpan(maxLineSpan) }) {
                Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Text(loc.string("ui_achievements"), style = MaterialTheme.typography.headlineLarge, fontWeight = FontWeight.Bold)
                    Text("${loc.string("ui_unlocked")}: $unlocked / ${statuses.size}", style = MaterialTheme.typography.bodyMedium)
                    LinearProgressIndicator(
                        progress = { unlocked.toFloat() / maxOf(statuses.size, 1) },
                        modifier = Modifier.widthIn(max = 240.dp).fillMaxWidth(),
                        color = MaterialTheme.colorScheme.primary,
                    )
                }
            }
            items(statuses, key = { it.achievement.id }) { status ->
                AchievementTile(status, loc) { selected = status }
            }
        }
    }

    selected?.let { status ->
        AchievementDialog(status, loc, context = null) { selected = null }
    }
}

/** An achievement with its description and – once unlocked – sharing; `context` names e.g. the rose */
@Composable
fun AchievementDialog(status: AchievementStatus, loc: Localizer, context: String?, onDismiss: () -> Unit) {
    val androidContext = LocalContext.current
    val scope = rememberCoroutineScope()
    val title = loc.achievementTitle(status.achievement) + (context?.let { " · $it" } ?: "")
    val description = loc.achievementDescription(status.achievement)
    val unlockedAt = status.unlockedAt?.let { formatDay(loc, it) }
    AlertDialog(
        onDismissRequest = onDismiss,
        icon = { AchievementBadge(status.achievement, status.isUnlocked, size = 72.dp) },
        title = { Text(loc.achievementTitle(status.achievement), textAlign = TextAlign.Center) },
        text = {
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Text(
                    listOfNotNull(context, description, unlockedAt ?: "${status.value} / ${status.achievement.target}")
                        .joinToString("\n\n"),
                    textAlign = TextAlign.Center,
                    modifier = Modifier.fillMaxWidth(),
                )
            }
        },
        confirmButton = { TextButton(onClick = onDismiss) { Text(loc.string("ui_done")) } },
        dismissButton = {
            if (unlockedAt != null) {
                val card = rememberShareCardLayer {
                    ShareCard(PrayIcons.achievement(status.achievement.icon), status.achievement.tint, title, description, unlockedAt)
                }
                TextButton(onClick = {
                    scope.launch { shareCard(androidContext, card, "🏅 $title\n$description\n$unlockedAt · Pray") }
                }) {
                    Icon(Icons.Filled.Share, contentDescription = null, modifier = Modifier.size(18.dp))
                    Text(" ${loc.string("ui_share")}")
                }
            }
        },
    )
}

fun formatDay(loc: Localizer, millis: Long, style: FormatStyle = FormatStyle.MEDIUM): String =
    loc.format(Instant.ofEpochMilli(millis).atZone(ZoneId.systemDefault()).toLocalDate(), style)

/** Opens the system share sheet with a text */
fun share(context: Context, text: String) {
    val intent = Intent(Intent.ACTION_SEND).apply {
        type = "text/plain"
        putExtra(Intent.EXTRA_TEXT, text)
    }
    context.startActivity(Intent.createChooser(intent, null))
}

@Composable
private fun AchievementTile(status: AchievementStatus, loc: Localizer, onClick: () -> Unit) {
    GlassCard(Modifier.fillMaxWidth(), onClick = onClick) {
        Column(
            Modifier.fillMaxWidth().padding(14.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            AchievementBadge(status.achievement, status.isUnlocked)
            Text(loc.achievementTitle(status.achievement), style = MaterialTheme.typography.titleSmall,
                fontWeight = FontWeight.Bold, textAlign = TextAlign.Center)
            Text(loc.achievementDescription(status.achievement), style = MaterialTheme.typography.bodySmall,
                textAlign = TextAlign.Center, color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.75f))
            val unlockedAt = status.unlockedAt
            if (unlockedAt != null) {
                Text(formatDay(loc, unlockedAt), style = MaterialTheme.typography.labelSmall, fontWeight = FontWeight.SemiBold)
            } else if (status.achievement.target > 1) {
                LinearProgressIndicator(progress = { status.fraction }, modifier = Modifier.fillMaxWidth(),
                    color = MaterialTheme.colorScheme.primary)
                Text("${status.value} / ${status.achievement.target}", style = MaterialTheme.typography.labelSmall)
            }
        }
    }
}

@Composable
fun AchievementBadge(achievement: Achievement, unlocked: Boolean, size: Dp = 64.dp) {
    Box(contentAlignment = Alignment.BottomEnd) {
        Box(
            Modifier
                .size(size)
                .background(if (unlocked) achievement.tint.copy(alpha = 0.85f) else Color.Transparent, CircleShape)
                .border(1.dp, if (unlocked) Color.Transparent else MaterialTheme.colorScheme.onSurface.copy(alpha = 0.25f), CircleShape),
            contentAlignment = Alignment.Center,
        ) {
            Icon(
                if (unlocked) PrayIcons.achievement(achievement.icon) else Icons.Filled.Lock,
                contentDescription = null,
                modifier = Modifier.size(size * 0.45f),
                tint = if (unlocked) Color.White else MaterialTheme.colorScheme.onSurface.copy(alpha = 0.55f),
            )
        }
        if (achievement.showsTarget) {
            Text(
                "${achievement.target}",
                fontSize = (size.value * 0.2f).sp,
                fontWeight = FontWeight.Bold,
                color = if (unlocked) Color.White else MaterialTheme.colorScheme.onSurface,
                modifier = Modifier
                    .offset(4.dp, 4.dp)
                    .background(achievement.tint.copy(alpha = if (unlocked) 1f else 0.3f), CircleShape)
                    .padding(horizontal = 6.dp, vertical = 1.dp),
            )
        }
    }
}

/** A newly unlocked achievement at the top of the screen; disappears after 4 seconds */
@Composable
fun AchievementToast(app: AppState, loc: Localizer, onOpen: () -> Unit) {
    val id = app.newlyUnlocked.firstOrNull() ?: return
    val achievement = Achievements.byId[id] ?: return
    LaunchedEffect(id) {
        delay(4000)
        app.dismissFirstUnlocked()
    }
    Box(Modifier.fillMaxWidth().statusBarsPadding().padding(16.dp), contentAlignment = Alignment.TopCenter) {
        GlassCard(tint = achievement.tint, onClick = {
            app.dismissFirstUnlocked()
            onOpen()
        }) {
            Row(Modifier.padding(horizontal = 16.dp, vertical = 12.dp), verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                AchievementBadge(achievement, unlocked = true, size = 40.dp)
                Column {
                    Text(loc.string("ui_new_achievement"), style = MaterialTheme.typography.labelMedium)
                    Text(loc.achievementTitle(achievement), style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                }
            }
        }
    }
}
