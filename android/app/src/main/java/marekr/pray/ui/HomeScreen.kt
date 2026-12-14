package marekr.pray.ui

import androidx.compose.foundation.border
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.systemBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.CalendarMonth
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.automirrored.filled.HelpOutline
import androidx.compose.material3.IconButton
import androidx.compose.material.icons.filled.EmojiEvents
import androidx.compose.material.icons.filled.FormatQuote
import androidx.compose.material.icons.filled.LocalFireDepartment
import androidx.compose.material.icons.filled.Language
import androidx.compose.material.icons.filled.Verified
import androidx.compose.material.icons.filled.WaterDrop
import androidx.compose.material.icons.filled.Workspaces
import androidx.compose.material.icons.filled.VolunteerActivism
import androidx.compose.material.icons.filled.Notifications
import marekr.pray.ANGELUS_TINT
import marekr.pray.Liturgy
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import marekr.pray.Achievements
import marekr.pray.Challenge
import marekr.pray.Challenges
import marekr.pray.Litany
import marekr.pray.WayOfTheCross
import androidx.compose.material.icons.filled.Shield
import androidx.compose.material.icons.filled.Stars
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.ui.semantics.semantics
import marekr.pray.AppState
import marekr.pray.AppLanguage
import marekr.pray.Localizer
import marekr.pray.MysterySet
import marekr.pray.PompeianProgress
import marekr.pray.RosaryAdditions
import marekr.pray.Routes
import marekr.pray.SessionInfo
import marekr.pray.YearSummary
import marekr.pray.roseMysteryFullTitle
import java.time.LocalDate

@Composable
fun HomeScreen(loc: Localizer, app: AppState, onOpen: (String) -> Unit) {
    val today = MysterySet.forDay()
    val daySubtitle = "${loc.title("text_day_mysteries")}: ${loc.string(today.titleKey)}"

    TintedBackground(tint = Color(0.36f, 0.42f, 0.92f)) {
        Column(
            Modifier
                .fillMaxSize()
                .systemBarsPadding()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp)
                .padding(bottom = 30.dp),
            verticalArrangement = Arrangement.spacedBy(18.dp),
        ) {
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                // The buttons on glass capsules, as on iOS
                GlassButtons { LanguageMenu(loc) }
                Spacer(Modifier.weight(1f))
                GlassButtons {
                    IconButton(onClick = { onOpen(Routes.GUIDE) }) {
                        Icon(Icons.AutoMirrored.Filled.HelpOutline, contentDescription = loc.string("ui_guide"))
                    }
                    IconButton(onClick = { onOpen(Routes.SETTINGS) }) {
                        Icon(Icons.Filled.Settings, contentDescription = loc.title("text_settings"))
                    }
                }
            }

            // The same cross and name as on the title screen, at a smaller scale
            Column(Modifier.align(Alignment.CenterHorizontally), horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(10.dp)) {
                GlowingCross(SessionInfo.ROSARY_TINT, 46.dp, 80.dp, glow = 14.dp, heartbeat = true)
                AppName(SessionInfo.ROSARY_TINT, 34, 2.5f)
            }

            // All prayers behind one tile – the home screen stays short (as on iOS)
            PrayerCard(Icons.Filled.VolunteerActivism, loc.string("ui_prayers"), loc.string("ui_prayers_hint"),
                SessionInfo.ROSARY_TINT, tintedGlass = false) {
                onOpen(Routes.PRAYERS)
            }

            WeekStrip(loc, app) { onOpen(Routes.HISTORY) }
            // The challenge of the season: Advent, Lent, May, October
            Challenges.current()?.let { ChallengeRow(loc, app, it) }
            LiturgyRow(loc) { onOpen(Routes.LITURGY) }
            if (YearSummary.isSeason() && app.log.isNotEmpty()) YearSummaryRow(loc) { onOpen(Routes.YEAR_SUMMARY) }
            else if (YearSummary.isMonthSeason() && app.log.isNotEmpty()) MonthSummaryRow(loc) { onOpen(Routes.MONTH_SUMMARY) }
            IntentionsRow(loc, app) { onOpen(Routes.INTENTIONS) }
            CollectionRow(loc, app) { onOpen(Routes.COLLECTION) }
            AchievementsRow(loc, app) { onOpen(Routes.ACHIEVEMENTS) }
        }
    }
}

/** One rose: its mystery; several: how many there are and how many decades are prayed today */
private fun roseSubtitle(loc: Localizer, app: AppState): String = when (app.roses.size) {
    0 -> loc.string("ui_rose_join_hint")
    1 -> loc.roseMysteryFullTitle(app.roses[0].mystery())
    else -> {
        val prayed = app.roses.count { app.roseSummary(it.id).prayedToday() }
        "${loc.string("ui_rose_roses")}: ${app.roses.size} · ${loc.string("ui_rose_today")}: $prayed / ${app.roses.size}"
    }
}

private fun pompeianSubtitle(loc: Localizer, p: PompeianProgress): String {
    if (p.isFinished) return loc.string("ui_completed")
    val phase = loc.string(if (p.isPetition) "ui_petition" else "ui_thanksgiving")
    return "${loc.string("ui_day")} ${p.displayDay} / ${PompeianProgress.TOTAL_DAYS} · $phase"
}

@Composable
fun PrayerCard(
    icon: ImageVector,
    title: String,
    subtitle: String?,
    tint: Color,
    /** The card in the prayer color (the prayer cards) or neutral like the rows below it */
    tintedGlass: Boolean = true,
    onClick: () -> Unit,
) {
    GlassCard(Modifier.fillMaxWidth(), tint = if (tintedGlass) tint else null, onClick = onClick) {
        Row(Modifier.padding(18.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(
                Modifier
                    .size(58.dp)
                    .background(tint.copy(alpha = 0.55f), CircleShape),
                contentAlignment = Alignment.Center,
            ) {
                Icon(icon, contentDescription = null, modifier = Modifier.size(30.dp))
            }
            Column(Modifier.padding(start = 16.dp).weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(title, style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
                if (subtitle != null) {
                    Text(subtitle, style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.75f))
                }
            }
            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null,
                tint = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.6f))
        }
    }
}

/** The last 7 days with the prayer day counter and the streak */
@Composable
private fun WeekStrip(loc: Localizer, app: AppState, onClick: () -> Unit) {
    val today = LocalDate.now()
    val days = (6 downTo 0).map { today.minusDays(it.toLong()) }
    val prayerDays = app.prayerDays

    GlassCard(Modifier.fillMaxWidth(), onClick = onClick) {
        Column(Modifier.padding(18.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                Icon(Icons.Filled.CalendarMonth, null, Modifier.size(18.dp))
                Text(loc.string("ui_history"), style = MaterialTheme.typography.titleSmall, modifier = Modifier.weight(1f))
                if (prayerDays.isNotEmpty()) {
                    Counter(Icons.Filled.Verified, prayerDays.size, "${loc.string("ui_prayer_days")}: ${prayerDays.size}")
                }
                if (app.streak > 0) {
                    // A shield while yesterday was missed but protected – today keeps the streak going
                    val protected = !app.isTodayPrayerDay && app.isStreakProtected
                    Counter(if (protected) Icons.Filled.Shield else Icons.Filled.LocalFireDepartment, app.streak,
                        "${loc.string("ui_streak")}: ${app.streak}" + if (protected) ". ${loc.string("ui_streak_protected")}" else "")
                }
                Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null,
                    tint = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.6f))
            }
            Row(Modifier.fillMaxWidth()) {
                days.forEach { day ->
                    val first = app.entries(day).firstOrNull()
                    Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
                        val circle = Modifier.size(30.dp)
                        if (first != null) {
                            Box(circle.background(SessionInfo.tint(first.sessionId).copy(alpha = 0.85f), CircleShape),
                                contentAlignment = Alignment.Center) {
                                Icon(Icons.Filled.Check, null, Modifier.size(16.dp), tint = Color.White)
                            }
                        } else {
                            Box(circle.border(1.dp, MaterialTheme.colorScheme.onSurface.copy(alpha = 0.3f), CircleShape))
                        }
                        Text(
                            "${day.dayOfMonth}",
                            style = MaterialTheme.typography.labelSmall,
                            modifier = Modifier.padding(top = 6.dp),
                            color = MaterialTheme.colorScheme.onSurface.copy(alpha = if (day == today) 1f else 0.65f),
                        )
                    }
                }
            }
        }
    }
}

/** The challenge of the season with its progress */
@Composable
private fun ChallengeRow(loc: Localizer, app: AppState, challenge: Challenge) {
    val done = minOf(Challenges.days(challenge, app.log).size, challenge.target)
    val finished = done >= challenge.target
    GlassCard(Modifier.fillMaxWidth().semantics(mergeDescendants = true) {}) {
        Row(Modifier.padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(52.dp).background(challenge.kind.tint.copy(alpha = 0.55f), CircleShape),
                contentAlignment = Alignment.Center) {
                Icon(if (finished) Icons.Filled.Verified else PrayIcons.achievement("challenge_${challenge.kind.rawValue}"), null)
            }
            Column(Modifier.padding(start = 14.dp).weight(1f), verticalArrangement = Arrangement.spacedBy(5.dp)) {
                Text(loc.string(challenge.kind.titleKey), style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
                Text(loc.string(challenge.kind.descKey).replace("%d", "${challenge.target}"), style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.75f))
                LinearProgressIndicator(progress = { done.toFloat() / challenge.target }, modifier = Modifier.fillMaxWidth(),
                    color = challenge.kind.tint)
                Text("$done / ${challenge.target}", style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.75f))
            }
        }
    }
}

/** Unlocked achievements with the three most recent badges */
@Composable
private fun AchievementsRow(loc: Localizer, app: AppState, onClick: () -> Unit) {
    val unlocked = app.achievements.values.filter { it.isUnlocked }
    val recent = unlocked.sortedByDescending { it.unlockedAt }.take(3)

    GlassCard(Modifier.fillMaxWidth(), onClick = onClick) {
        Row(Modifier.padding(18.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(52.dp).background(Color(0.95f, 0.74f, 0.30f).copy(alpha = 0.55f), CircleShape),
                contentAlignment = Alignment.Center) {
                Icon(Icons.Filled.EmojiEvents, contentDescription = null)
            }
            Column(Modifier.padding(start = 14.dp).weight(1f)) {
                Text(loc.string("ui_achievements"), style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
                Text("${loc.string("ui_unlocked")}: ${unlocked.size} / ${Achievements.all.size}",
                    style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.75f))
            }
            Row(horizontalArrangement = Arrangement.spacedBy((-10).dp)) {
                recent.forEach { AchievementBadge(it.achievement, unlocked = true, size = 32.dp) }
            }
            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null,
                tint = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.6f))
        }
    }
}

@Composable
private fun Counter(icon: ImageVector, value: Int, description: String) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Icon(icon, contentDescription = description, modifier = Modifier.size(16.dp))
        Text(" $value", style = MaterialTheme.typography.titleSmall)
    }
}

/** All the prayers, behind the "Prayers" tile on the home screen – the same cards as before, and the Angelus */
@Composable
fun PrayersScreen(loc: Localizer, app: AppState, onBack: () -> Unit, onOpen: (String) -> Unit) {
    val today = MysterySet.forDay()
    val daySubtitle = "${loc.title("text_day_mysteries")}: ${loc.string(today.titleKey)}"
    TintedScreen(SessionInfo.ROSARY_TINT, onBack) { modifier ->
        Column(
            modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp).padding(bottom = 30.dp),
            verticalArrangement = Arrangement.spacedBy(18.dp),
        ) {
            Text(loc.string("ui_prayers"), style = MaterialTheme.typography.headlineLarge, fontWeight = FontWeight.Bold)
            PrayerCard(Icons.Filled.Workspaces, loc.title("text_rosary"), daySubtitle, SessionInfo.ROSARY_TINT) {
                onOpen(Routes.MYSTERIES)
            }
            PrayerCard(Icons.Filled.FormatQuote, loc.title("text_rosary_additions"), daySubtitle, RosaryAdditions.TINT) {
                onOpen(Routes.ADDITIONS_MYSTERIES)
            }
            PrayerCard(
                Icons.Filled.WaterDrop,
                loc.title("text_chaplet"),
                if (app.completedChaplets > 0) "${loc.string("ui_completed")}: ${app.completedChaplets}" else null,
                SessionInfo.CHAPLET_TINT,
            ) { onOpen(Routes.CHAPLET) }
            PrayerCard(
                Icons.Filled.CalendarMonth,
                loc.title("text_pompeian"),
                pompeianSubtitle(loc, app.pompeian),
                SessionInfo.POMPEIAN_TINT,
            ) { onOpen(Routes.POMPEIAN) }

            // Only the mystery of the month here – the counter is inside the rose
            PrayerCard(PrayIcons.rose, loc.title("text_rose"), roseSubtitle(loc, app), SessionInfo.ROSE_TINT) {
                onOpen(Routes.ROSE)
            }

            // The noon prayer of the season – the Regina Caeli from Easter to Pentecost
            PrayerCard(
                Icons.Filled.Notifications,
                loc.title(if (Liturgy.isEasterSeason(LocalDate.now())) "text_regina_caeli" else "ui_angelus_reminder"),
                null,
                ANGELUS_TINT,
            ) { onOpen(Routes.ANGELUS) }
            PrayerCard(Icons.Filled.Stars, loc.title(Litany.LORETO.titleKey), null, Litany.TINT) {
                onOpen(Routes.litany(Litany.LORETO))
            }
            PrayerCard(PrayIcons.latinCross, loc.string(WayOfTheCross.TITLE_KEY), loc.string("ui_way_of_cross_hint"), WayOfTheCross.TINT) {
                onOpen(Routes.WAY_OF_CROSS)
            }
        }
    }
}
