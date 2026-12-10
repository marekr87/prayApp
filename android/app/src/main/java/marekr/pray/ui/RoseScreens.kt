package marekr.pray.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.AddCircle
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Eco
import androidx.compose.material.icons.filled.Groups
import androidx.compose.material.icons.filled.PersonAdd
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Share
import androidx.compose.material.icons.filled.Verified
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import marekr.pray.AchievementStatus
import marekr.pray.AppState
import marekr.pray.LanguageDomain
import marekr.pray.Localizer
import marekr.pray.MysterySet
import marekr.pray.RoseChangeDay
import marekr.pray.RoseMembership
import marekr.pray.RoseMystery
import marekr.pray.RoseSummary
import marekr.pray.SessionInfo
import marekr.pray.SessionProgress
import marekr.pray.Settings
import marekr.pray.achievementDescription
import marekr.pray.achievementTitle
import marekr.pray.roseMysteryFullTitle
import marekr.pray.roseMysteryTitle
import marekr.pray.roseName
import marekr.pray.roseRosterText
import marekr.pray.RoseInvite
import marekr.pray.roseInviteText
import androidx.compose.material.icons.automirrored.filled.Send
import java.time.format.DateTimeFormatter
import java.util.Locale

private val TINT = SessionInfo.ROSE_TINT
private const val MAX_MEMBERS = 20

/** Where the rose screens lead */
class RoseActions(
    val openRose: (String) -> Unit,
    val pray: (String) -> Unit,
    val openMembers: (String) -> Unit,
    val join: () -> Unit,
    val back: () -> Unit,
)

// MARK: - Entry: one rose, the list of roses, or joining

/** With no rose it shows joining, with one rose that rose directly, with several roses the list */
@Composable
fun RoseHubScreen(
    loc: Localizer,
    app: AppState,
    progress: SessionProgress,
    settings: Settings,
    reminders: ReminderControls,
    actions: RoseActions,
) {
    when (app.roses.size) {
        0 -> RoseJoinScreen(loc, app, addsAnother = false, onBack = actions.back)
        1 -> RoseScreen(loc, app, progress, settings, reminders, app.roses[0].id, actions, showsAdd = true)
        else -> RoseListScreen(loc, app, actions)
    }
}

/** All roses with their mystery of the month; choose one to pray with or add a new one */
@Composable
private fun RoseListScreen(loc: Localizer, app: AppState, actions: RoseActions) {
    TintedScreen(TINT, actions.back) { modifier ->
        Column(
            modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp).padding(bottom = 30.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Title(loc.title("text_rose"))
            app.roses.forEach { rose ->
                val prayed = app.roseSummary(rose.id).prayedToday()
                PrayerCard(PrayIcons.rose, loc.roseName(rose, app.roses),
                    loc.roseMysteryFullTitle(rose.mystery()) + if (prayed) " · ✓" else "", TINT) { actions.openRose(rose.id) }
            }
            Section {
                Row(Modifier.fillMaxWidth().clickable(onClick = actions.join).padding(16.dp),
                    verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Filled.AddCircle, contentDescription = null, tint = TINT)
                    Text("  ${loc.string("ui_rose_add")}", fontWeight = FontWeight.SemiBold)
                }
            }
        }
    }
}

// MARK: - Joining a rose

@Composable
fun RoseJoinScreen(
    loc: Localizer,
    app: AppState,
    addsAnother: Boolean,
    onBack: () -> Unit,
    /** Opened from an invitation link: the settings of the rose are filled in */
    invite: RoseInvite? = null,
) {
    var mystery by remember { mutableStateOf(invite?.mystery ?: RoseMystery.all[0]) }
    var changeDay by remember { mutableStateOf(invite?.changeDay ?: RoseChangeDay.FIRST_SUNDAY) }
    var name by remember { mutableStateOf(invite?.name.orEmpty()) }
    var intention by remember { mutableStateOf(invite?.intention.orEmpty()) }

    TintedScreen(TINT, onBack) { modifier ->
        Column(
            modifier.fillMaxSize().imePadding().verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp).padding(bottom = 30.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Title(loc.title("text_rose"))
            Section {
                Row(Modifier.padding(16.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Icon(PrayIcons.rose, contentDescription = null, tint = TINT)
                    Text(loc.string("ui_rose_about"), style = MaterialTheme.typography.bodyMedium)
                }
            }
            Section {
                MysteryPickerRow(loc, loc.string("ui_rose_my_mystery"), mystery) { mystery = it }
                Divider()
                ChangeDayRow(loc, changeDay) { changeDay = it }
                Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    OutlinedTextField(name, { name = it }, Modifier.fillMaxWidth(), singleLine = true,
                        label = { Text(loc.string("ui_rose_name")) })
                    OutlinedTextField(intention, { intention = it }, Modifier.fillMaxWidth(), maxLines = 4,
                        label = { Text(loc.string("ui_rose_intention_placeholder")) })
                }
            }
            Button(
                onClick = {
                    app.addRose(RoseMembership.join(mystery, changeDay, name.trim(), intention.trim())
                        .copy(includesIntroduction = invite?.includesIntroduction ?: false))
                    if (addsAnother) onBack()
                },
                modifier = Modifier.fillMaxWidth().heightIn(min = 52.dp),
                colors = ButtonDefaults.buttonColors(containerColor = TINT, contentColor = Color.White),
            ) {
                Icon(Icons.Filled.PersonAdd, contentDescription = null)
                Text("  ${loc.string("ui_rose_join")}", fontWeight = FontWeight.SemiBold)
            }
        }
    }
}

// MARK: - One rose

/** A rose: the mystery of the month, the counter, the intention, its achievements and settings */
@Composable
fun RoseScreen(
    loc: Localizer,
    app: AppState,
    progress: SessionProgress,
    settings: Settings,
    reminders: ReminderControls,
    roseId: String,
    actions: RoseActions,
    showsAdd: Boolean = false,
) {
    val rose = app.rose(roseId) ?: return
    val summary = app.roseSummary(roseId)
    val mystery = rose.mystery()
    val start = rose.periodStart()
    val next = rose.nextChange()
    val inProgress = progress.index(rose.sessionId) > 0
    val context = LocalContext.current
    var confirmLeave by remember { mutableStateOf(false) }
    var permissionDenied by remember { mutableStateOf(false) }
    var selectedAchievement by remember { mutableStateOf<AchievementStatus?>(null) }
    // Texts are edited here and saved when leaving the screen – not on every keystroke
    var intentionDraft by remember(roseId) { mutableStateOf(rose.intention) }
    var nameDraft by remember(roseId) { mutableStateOf(rose.name) }
    fun saveDrafts() = app.updateRose(roseId) { it.copy(intention = intentionDraft.trim(), name = nameDraft.trim()) }
    DisposableEffect(roseId) { onDispose { saveDrafts() } }

    TintedScreen(
        TINT,
        { saveDrafts(); actions.back() },
        actions = {
            if (showsAdd) IconButton(onClick = actions.join) { Icon(Icons.Filled.Add, contentDescription = loc.string("ui_rose_add")) }
        },
    ) { modifier ->
        Column(
            modifier.fillMaxSize().imePadding().verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp).padding(bottom = 30.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Title(loc.roseName(rose, app.roses))

            // The mystery of the month and the decade
            Section {
                Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Text(loc.string(mystery.set.titleKey, LanguageDomain.ROSARY).uppercase(),
                        style = MaterialTheme.typography.labelMedium, color = secondary())
                    Text(loc.roseMysteryTitle(mystery), style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Filled.Eco, contentDescription = null, modifier = Modifier.size(16.dp), tint = secondary())
                        Text(" ${loc.string("ui_fruit", LanguageDomain.ROSARY)}: " +
                            loc.string(mystery.set.fruitKey(mystery.number), LanguageDomain.ROSARY),
                            style = MaterialTheme.typography.bodySmall, color = secondary())
                    }
                }
                Divider()
                Row(Modifier.fillMaxWidth().clickable { saveDrafts(); actions.pray(roseId) }.padding(16.dp),
                    verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Filled.PlayArrow, contentDescription = null, tint = TINT)
                    Text("  ${loc.string(if (inProgress) "ui_resume" else "ui_rose_pray")}", color = TINT,
                        fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
                    Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null, tint = secondary())
                }
                if (summary.prayedToday()) {
                    Divider()
                    Row(Modifier.padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Filled.Verified, contentDescription = null, tint = TINT)
                        Text("  ${loc.string("ui_rose_prayed_today")}", color = TINT)
                    }
                }
            }

            // The counter – only here, inside the rose
            Section(loc.string("ui_rose_progress")) {
                ValueRow(loc.string("ui_rose_this_month"), "${summary.daysPrayed(start, next)} / ${RoseSummary.periodLength(start, next)}")
                ValueRow(loc.string("ui_streak"), "${summary.streak()}")
                ValueRow(loc.string("ui_rose_total"), "${summary.total}")
                ValueRow(loc.string("ui_rose_cycle"), "${rose.monthInCycle()} / ${RoseMystery.all.size}")
            }

            // Achievements of this rose – tap to see and share
            Section(loc.string("ui_rose_achievements")) {
                summary.achievements.forEach { status ->
                    Row(
                        Modifier.fillMaxWidth().clickable { selectedAchievement = status }.padding(horizontal = 16.dp, vertical = 10.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        AchievementBadge(status.achievement, status.isUnlocked, size = 40.dp)
                        Column(Modifier.weight(1f)) {
                            Text(loc.achievementTitle(status.achievement), style = MaterialTheme.typography.bodyMedium,
                                fontWeight = FontWeight.SemiBold)
                            Text(loc.achievementDescription(status.achievement), style = MaterialTheme.typography.bodySmall,
                                color = secondary())
                        }
                        Text(if (status.isUnlocked) "✓" else "${status.value} / ${status.achievement.target}",
                            fontWeight = FontWeight.SemiBold, color = if (status.isUnlocked) TINT else secondary())
                    }
                }
            }

            Section(loc.string("ui_rose_intention")) {
                OutlinedTextField(intentionDraft, { intentionDraft = it }, Modifier.fillMaxWidth().padding(16.dp),
                    maxLines = 6, placeholder = { Text(loc.string("ui_rose_intention_placeholder")) })
            }

            Section(loc.string("ui_rose_next_change")) {
                ValueRow(loc.string("ui_rose_next_change"),
                    next.format(DateTimeFormatter.ofPattern("EEEE, d MMMM", Locale.forLanguageTag(loc.language.code))))
                ValueRow(loc.string("ui_rose_next_mystery"), loc.roseMysteryTitle(rose.mystery(next)))
            }

            Section(loc.string("ui_rose_settings")) {
                OutlinedTextField(nameDraft, { nameDraft = it }, Modifier.fillMaxWidth().padding(16.dp), singleLine = true,
                    label = { Text(loc.string("ui_rose_name")) })
                MysteryPickerRow(loc, loc.string("ui_rose_my_mystery"), mystery) { new ->
                    app.updateRose(roseId) { it.withMystery(new) }
                }
                Divider()
                ChangeDayRow(loc, rose.change) { day -> app.updateRose(roseId) { it.withChangeDay(day) } }
                Divider()
                Row(Modifier.fillMaxWidth().padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text(loc.string("ui_rose_introduction"), modifier = Modifier.weight(1f))
                    Switch(rose.includesIntroduction, { on -> app.updateRose(roseId) { it.copy(includesIntroduction = on) } })
                }
                Footer(loc.string("ui_rose_introduction_hint"))
                Divider()
                // An invitation with the settings of the rose; the invited person chooses the mystery
                Row(Modifier.fillMaxWidth().clickable { share(context, loc.roseInviteText(RoseInvite(rose))) }.padding(16.dp),
                    verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Filled.PersonAdd, contentDescription = null, tint = TINT)
                    Text("  ${loc.string("ui_rose_invite")}")
                }
            }

            // One daily reminder for all roses, and a notice with the new mystery on the change day
            Section {
                Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text(loc.string("ui_rose_reminder"), modifier = Modifier.weight(1f))
                    Switch(settings.roseOn, { on ->
                        if (!on) {
                            settings.roseOn = false
                            reminders.reschedule()
                        } else {
                            reminders.requestPermission { granted ->
                                permissionDenied = !granted
                                settings.roseOn = granted
                                reminders.reschedule()
                            }
                        }
                    })
                }
                if (settings.roseOn) {
                    ReminderTimeRow(loc, settings.roseTime) {
                        settings.roseTime = it
                        reminders.reschedule()
                    }
                }
                Footer(loc.string(if (permissionDenied) "ui_notifications_denied" else "ui_rose_reminder_hint"))
            }

            Section {
                Row(Modifier.fillMaxWidth().clickable { saveDrafts(); actions.openMembers(roseId) }.padding(16.dp),
                    verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Filled.Groups, contentDescription = null)
                    Text("  ${loc.string("ui_rose_zelator")}", modifier = Modifier.weight(1f))
                    Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null, tint = secondary())
                }
                Footer(loc.string("ui_rose_zelator_hint"))
            }

            TextButton(onClick = { confirmLeave = true }, modifier = Modifier.fillMaxWidth()) {
                Text(loc.string("ui_rose_leave"), color = MaterialTheme.colorScheme.error)
            }
        }
    }

    if (confirmLeave) {
        PrayAlertDialog(
            onDismissRequest = { confirmLeave = false },
            title = { Text(loc.string("ui_rose_leave_title")) },
            text = { Text(loc.string("ui_rose_leave_message")) },
            confirmButton = {
                TextButton(onClick = {
                    confirmLeave = false
                    // With several roses go back to the list; with one the joining screen appears in place
                    val hadSeveral = app.roses.size > 1
                    app.removeRose(roseId)
                    if (hadSeveral) actions.back()
                }) { Text(loc.string("ui_rose_leave"), color = MaterialTheme.colorScheme.error) }
            },
            dismissButton = { TextButton(onClick = { confirmLeave = false }) { Text(loc.string("ui_cancel")) } },
        )
    }

    selectedAchievement?.let { status ->
        AchievementDialog(status, loc, context = loc.roseName(rose, app.roses)) { selectedAchievement = null }
    }
}

// MARK: - Members (for the zelator)

/**
 * The person who leads the rose writes down the members; the app hands out the mysteries
 * every month and prepares the list to send to the group.
 */
@Composable
fun RoseMembersScreen(loc: Localizer, app: AppState, roseId: String, onBack: () -> Unit) {
    val rose = app.rose(roseId) ?: return
    val context = LocalContext.current

    TintedScreen(TINT, onBack) { modifier ->
        Column(
            modifier.fillMaxSize().imePadding().verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp).padding(bottom = 30.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Title(loc.string("ui_rose_members"))
            Section { Text(loc.string("ui_rose_zelator_hint"), Modifier.padding(16.dp), style = MaterialTheme.typography.bodyMedium) }

            Section(loc.string("ui_rose_members")) {
                rose.roster.forEachIndexed { position, member ->
                    Row(Modifier.fillMaxWidth().padding(start = 16.dp, end = 4.dp, top = 6.dp, bottom = 6.dp),
                        verticalAlignment = Alignment.CenterVertically) {
                        Text("${position + 1}.", color = secondary(), modifier = Modifier.padding(end = 10.dp))
                        Column(Modifier.weight(1f)) {
                            OutlinedTextField(
                                member,
                                { name -> app.updateRose(roseId) { r -> r.copy(roster = r.roster.toMutableList().also { it[position] = name }) } },
                                Modifier.fillMaxWidth(), singleLine = true,
                                placeholder = { Text(loc.string("ui_rose_member_placeholder")) },
                            )
                            Text(loc.roseMysteryFullTitle(rose.rosterMystery(position)), style = MaterialTheme.typography.bodySmall,
                                color = secondary(), modifier = Modifier.padding(top = 4.dp))
                        }
                        // An invitation with this member's mystery
                        IconButton(onClick = {
                            share(context, loc.roseInviteText(RoseInvite(rose, rose.rosterMystery(position))))
                        }) { Icon(Icons.AutoMirrored.Filled.Send, contentDescription = loc.string("ui_rose_invite"), tint = secondary()) }
                        IconButton(onClick = {
                            app.updateRose(roseId) { r -> r.copy(roster = r.roster.filterIndexed { i, _ -> i != position }) }
                        }) { Icon(Icons.Filled.Delete, contentDescription = null, tint = secondary()) }
                    }
                }
                if (rose.roster.size < MAX_MEMBERS) {
                    Row(Modifier.fillMaxWidth().clickable { app.updateRose(roseId) { it.copy(roster = it.roster + "") } }.padding(16.dp),
                        verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Filled.AddCircle, contentDescription = null, tint = TINT)
                        Text("  ${loc.string("ui_rose_add_member")}")
                    }
                }
            }

            if (rose.roster.isNotEmpty()) {
                Section {
                    MysteryPickerRow(loc, loc.string("ui_rose_first_member_mystery"), rose.rosterMystery(0), full = true) { new ->
                        app.updateRose(roseId) { it.withRosterFirstMystery(new) }
                    }
                    Divider()
                    Row(Modifier.fillMaxWidth().clickable { share(context, loc.roseRosterText(rose)) }.padding(16.dp),
                        verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Filled.Share, contentDescription = null)
                        Text("  ${loc.string("ui_rose_share_list")}")
                    }
                }
            }
        }
    }
}

// MARK: - Pieces

@Composable
private fun secondary() = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.65f)

@Composable
private fun Title(text: String) {
    Text(text, style = MaterialTheme.typography.headlineMedium, fontWeight = FontWeight.Bold,
        modifier = Modifier.fillMaxWidth().padding(bottom = 4.dp))
}

/** A grouped section like a Form section on iOS */
@Composable
private fun Section(header: String? = null, content: @Composable ColumnScope.() -> Unit) {
    Column {
        if (header != null) {
            Text(header.uppercase(), style = MaterialTheme.typography.labelMedium, color = secondary(),
                modifier = Modifier.padding(start = 16.dp, bottom = 6.dp))
        }
        GlassCard(Modifier.fillMaxWidth()) { Column(content = content) }
    }
}

@Composable
private fun Divider() = HorizontalDivider(Modifier.padding(start = 16.dp), color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.1f))

@Composable
private fun Footer(text: String) {
    Text(text, style = MaterialTheme.typography.bodySmall, color = secondary(),
        modifier = Modifier.padding(start = 16.dp, end = 16.dp, bottom = 14.dp))
}

@Composable
private fun ValueRow(label: String, value: String) {
    Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 12.dp), verticalAlignment = Alignment.CenterVertically) {
        Text(label, modifier = Modifier.weight(1f))
        Text(value, color = secondary(), fontWeight = FontWeight.Medium)
    }
}

/** Opens the list of the 20 mysteries grouped by their part */
@Composable
private fun MysteryPickerRow(loc: Localizer, title: String, selection: RoseMystery, full: Boolean = false,
                             onSelect: (RoseMystery) -> Unit) {
    var open by remember { mutableStateOf(false) }
    Row(Modifier.fillMaxWidth().clickable { open = true }.padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f)) {
            Text(title)
            Text(if (full) loc.roseMysteryFullTitle(selection) else loc.roseMysteryTitle(selection),
                style = MaterialTheme.typography.bodySmall, color = secondary())
        }
        Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null, tint = secondary())
    }
    if (open) {
        PrayAlertDialog(
            onDismissRequest = { open = false },
            title = { Text(title) },
            text = {
                LazyColumn {
                    MysterySet.entries.forEach { set ->
                        item(key = set.rawValue) {
                            Text(loc.string(set.titleKey, LanguageDomain.ROSARY).uppercase(), style = MaterialTheme.typography.labelMedium,
                                color = set.tint, modifier = Modifier.padding(top = 12.dp, bottom = 4.dp))
                        }
                        items((1..5).map { RoseMystery(set, it) }, key = { it.id }) { mystery ->
                            Text(
                                loc.roseMysteryTitle(mystery),
                                fontWeight = if (mystery == selection) FontWeight.Bold else FontWeight.Normal,
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .background(if (mystery == selection) TINT.copy(alpha = 0.2f) else Color.Transparent, RoundedCornerShape(8.dp))
                                    .clickable {
                                        onSelect(mystery)
                                        open = false
                                    }
                                    .padding(horizontal = 8.dp, vertical = 10.dp),
                            )
                        }
                    }
                }
            },
            confirmButton = { TextButton(onClick = { open = false }) { Text(loc.string("ui_cancel")) } },
        )
    }
}

@Composable
private fun ChangeDayRow(loc: Localizer, selection: RoseChangeDay, onSelect: (RoseChangeDay) -> Unit) {
    var open by remember { mutableStateOf(false) }
    Box {
        Row(Modifier.fillMaxWidth().clickable { open = true }.padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(loc.string("ui_rose_change_day"), modifier = Modifier.weight(1f))
            Text(loc.string(selection.titleKey), color = secondary())
        }
        PrayDropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            RoseChangeDay.entries.forEach { day ->
                DropdownMenuItem(text = { Text(loc.string(day.titleKey)) }, onClick = {
                    onSelect(day)
                    open = false
                })
            }
        }
    }
}
