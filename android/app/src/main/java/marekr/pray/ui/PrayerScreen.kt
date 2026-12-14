package marekr.pray.ui

import android.app.Activity
import android.view.WindowManager
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowForward
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowLeft
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Eco
import androidx.compose.material.icons.filled.KeyboardArrowDown
import androidx.compose.material.icons.filled.RadioButtonUnchecked
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material.icons.filled.Verified
import androidx.compose.material.icons.filled.MoreVert
import androidx.compose.material.icons.filled.TouchApp
import androidx.compose.material.icons.filled.Language
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.LocalContentColor
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.flow.drop
import kotlinx.coroutines.launch
import marekr.pray.AppState
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.foundation.gestures.detectTapGestures
import marekr.pray.LocalReadingMode
import marekr.pray.LocalPrayerText
import marekr.pray.PrayerText
import marekr.pray.SystemAccessibility
import marekr.pray.prayerStyle
import marekr.pray.AppLanguage
import marekr.pray.PrayerLockScreen
import marekr.pray.PrayerSound
import androidx.lifecycle.compose.LifecycleResumeEffect
import androidx.lifecycle.Lifecycle
import androidx.compose.material.icons.automirrored.filled.VolumeUp
import androidx.compose.material.icons.automirrored.outlined.VolumeUp
import marekr.pray.PrayerReader
import marekr.pray.ReadingService
import marekr.pray.addition
import marekr.pray.includesRest
import marekr.pray.RosaryAdditions
import marekr.pray.Settings
import marekr.pray.SoundPlayer
import marekr.pray.hailMaryParts
import marekr.pray.hint
import marekr.pray.Localizer
import marekr.pray.PrayerSession
import marekr.pray.PrayerStep
import marekr.pray.SessionProgress

/**
 * Prayer screen – works for the rosary, the chaplet and Pompeian novena parts.
 * Cards can be swiped or moved with the buttons; the step is remembered between launches.
 */
@Composable
fun PrayerScreen(
    session: PrayerSession,
    loc: Localizer,
    app: AppState,
    additions: RosaryAdditions,
    settings: Settings,
    /** Called when the prayer screen is left – the reminder about an unfinished prayer is scheduled then */
    onLeave: () -> Unit,
    onBack: () -> Unit,
    onFinish: (outsideApp: Boolean) -> Unit,
) {
    val progress = app.progress
    val lastIndex = session.steps.lastIndex
    /** The intention this prayer is offered for (kept until the prayer is finished) */
    var intentionId by remember(session.id) { mutableStateOf(app.intentionChoice.chosen(session.id)) }
    val intentionText = intentionId?.let { id -> app.intentions.firstOrNull { it.id == id }?.text }
    val pager = rememberPagerState(initialPage = progress.index(session.id).coerceIn(0, lastIndex)) { session.steps.size }
    val scope = rememberCoroutineScope()
    val haptics = LocalHapticFeedback.current
    val context = LocalContext.current
    /** A step changed with the Lock Screen buttons is followed without a sound */
    var followingLockScreen by remember { mutableStateOf(false) }
    var showStepPicker by remember { mutableStateOf(false) }
    var confirmOutsideApp by remember { mutableStateOf(false) }
    var moreOpen by remember { mutableStateOf(false) }
    var languageOpen by remember { mutableStateOf(false) }
    /** Counting with a rosary in hand: a dark screen, a tap anywhere is the next bead */
    var counting by remember { mutableStateOf(false) }
    /** The current praying (from its start) – changes when the prayer is started again, so additions start afresh */
    var runSeed by remember { mutableLongStateOf(progress.startDate(session.id) ?: 0L) }
    /** The own addition being written (null when the window is closed) */
    var editing by remember { mutableStateOf<String?>(null) }
    /** Bumped after writing an addition, so the cards show the new text */
    var ownVersion by remember { mutableIntStateOf(0) }

    val index = pager.currentPage
    val step = session.steps[index]
    val isLast = index == lastIndex

    fun content(key: String) = loc.string(key, session.domain)
    fun goTo(page: Int) = scope.launch { pager.animateScrollToPage(page) }

    /** Reading aloud: each step is read and the prayer moves on by itself */
    var readingAloud by remember { mutableStateOf(false) }
    var showNoVoice by remember { mutableStateOf(false) }
    val language = loc.language(session.domain)

    /** What is read for a step: for the announcement of a mystery its name and the meditation,
     *  otherwise the prayer itself (with the addition in the rosary with additions) */
    fun spokenText(page: Int): String {
        val s = session.steps[page]
        var body = loc.stepBody(s, session)
        additions.addition(s, session, loc, runSeed)?.let {
            body = RosaryAdditions.compose(body, it, language, includesRest(s, session))
        }
        return if (s.isAnnouncement) "${content(s.titleKey)}. $body" else body
    }

    /** The step being read – reading goes on from step to step also with the screen locked */
    var readingPage by remember { mutableIntStateOf(-1) }
    val lifecycle = androidx.lifecycle.compose.LocalLifecycleOwner.current.lifecycle

    fun readStep(page: Int) {
        readingPage = page
        val s = session.steps[page]
        ReadingService.show(context, loc.title(session.titleKey), content(s.titleKey), loc.string("ui_stop_reading"))
        PrayerReader.read(context, spokenText(page), language) {
            // Moves on only from the step that was read – not when the user has already moved on
            if (!readingAloud || readingPage != page) return@read
            when {
                // The prayer is finished by the user, as always
                page == lastIndex -> {
                    readingAloud = false
                    ReadingService.stop(context)
                }
                // In the background the cards do not move – the step is saved and shown on return
                !lifecycle.currentState.isAtLeast(Lifecycle.State.STARTED) -> {
                    progress.save(session.id, page + 1)
                    PrayerLockScreen.update(context, session, page + 1)
                    readStep(page + 1)
                }
                else -> goTo(page + 1)
            }
        }
    }

    fun toggleReading() {
        if (readingAloud) {
            readingAloud = false
            PrayerReader.stop(context)
            ReadingService.stop(context)
            return
        }
        PrayerReader.hasVoice(context, language) { has ->
            if (!has) {
                showNoVoice = true
            } else {
                readingAloud = true
                readStep(pager.currentPage)
            }
        }
    }

    // Reading aloud is for the open prayer only – it goes on with the screen locked
    // (ReadingService), and stops when the prayer is left or with the button in the notification
    DisposableEffect(session.id) {
        ReadingService.onStopRequested = {
            readingAloud = false
            PrayerReader.stop(context)
        }
        onDispose {
            ReadingService.onStopRequested = null
            PrayerReader.stop(context)
            ReadingService.stop(context)
        }
    }

    fun finish(outsideApp: Boolean) {
        if (settings.sounds) SoundPlayer.play(PrayerSound.FINISH)
        // First write to the log (it needs the start date), then clear the progress
        onFinish(outsideApp)
        progress.clear(session.id)
        additions.clearOwn(session.id)
    }

    // Saves the step and counts going back to the start as a new start
    LaunchedEffect(session.id) {
        progress.markStarted(session.id, pager.currentPage)
        runSeed = progress.startDate(session.id) ?: 0L
        if (settings.sounds) SoundPlayer.prepare()
        // Reading aloud at once, when chosen in the accessibility settings
        if (settings.autoRead) {
            PrayerReader.hasVoice(context, language) { has ->
                if (has && !readingAloud) {
                    readingAloud = true
                    readStep(pager.currentPage)
                }
            }
        }
        var previous = pager.currentPage
        snapshotFlow { pager.currentPage }.drop(1).collect { page ->
            progress.save(session.id, page)
            progress.markStarted(session.id, page)
            runSeed = progress.startDate(session.id) ?: 0L
            if (settings.haptics) {
                // A stronger tap at the start of a new decade – counting without looking
                val newDecade = session.steps[page].decade != null && session.steps[page].decade != session.steps[previous].decade
                haptics.performHapticFeedback(if (newDecade) HapticFeedbackType.LongPress else HapticFeedbackType.SegmentTick)
            }
            if (settings.sounds && !followingLockScreen) {
                SoundPlayer.play(PrayerSound.forTransition(session.steps[previous], session.steps[page]))
            }
            followingLockScreen = false
            previous = page
            // Reading aloud follows the card – also when the user moves on by hand
            // (not again for the step already being read, e.g. after coming back to the app)
            if (readingAloud && page != readingPage) readStep(page)
            PrayerLockScreen.update(context, session, page)
        }
    }

    /** Picks up progress saved outside this screen (the Lock Screen buttons) */
    fun syncWithSavedProgress() {
        val saved = progress.index(session.id).coerceIn(0, lastIndex)
        if (saved != pager.currentPage) {
            followingLockScreen = true
            scope.launch { pager.animateScrollToPage(saved) }
        }
    }
    DisposableEffect(session.id) {
        PrayerLockScreen.start(context, session, pager.currentPage)
        PrayerLockScreen.onMoved = { id -> if (id == session.id) syncWithSavedProgress() }
        onDispose {
            PrayerLockScreen.onMoved = null
            PrayerLockScreen.end(context)
            onLeave()
        }
    }
    LifecycleResumeEffect(session.id) {
        syncWithSavedProgress()
        onPauseOrDispose {}
    }
    KeepScreenOn()

    // The accessibility settings: a plain background, and the size and weight of the prayer text
    CompositionLocalProvider(
        LocalReadingMode provides (settings.readingMode || SystemAccessibility.highContrastText(context)),
        LocalPrayerText provides PrayerText(settings.textScale, settings.boldText),
    ) {
        TintedScreen(
            session.tint,
            onBack,
            showsLanguage = false,
            actions = {
                // The intention to offer the prayer for
                IntentionMenu(loc, app, intentionId) { id ->
                    intentionId = id
                    app.intentionChoice.choose(id, session.id)
                }
                IconButton(onClick = ::toggleReading) {
                    // In the prayer's color while reading
                    Icon(if (readingAloud) Icons.AutoMirrored.Filled.VolumeUp else Icons.AutoMirrored.Outlined.VolumeUp,
                        contentDescription = loc.string(if (readingAloud) "ui_stop_reading" else "ui_read_aloud"),
                        tint = if (readingAloud) session.tint else LocalContentColor.current)
                }
                // The rest in one menu: counting mode, starting again, prayed elsewhere and the language
                Box {
                    IconButton(onClick = { moreOpen = true }) {
                        Icon(Icons.Filled.MoreVert, contentDescription = loc.string("ui_more"))
                    }
                    PrayDropdownMenu(expanded = moreOpen, onDismissRequest = { moreOpen = false }) {
                        DropdownMenuItem(
                            text = { Text(loc.string("ui_counter_mode")) },
                            leadingIcon = { Icon(Icons.Filled.TouchApp, null) },
                            onClick = { moreOpen = false; counting = true },
                        )
                        DropdownMenuItem(
                            text = { Text(loc.string("ui_reset")) },
                            leadingIcon = { Icon(Icons.Filled.Refresh, null) },
                            onClick = { moreOpen = false; goTo(0) },
                        )
                        // Prayed elsewhere (e.g. in church) – mark it without going through the steps
                        DropdownMenuItem(
                            text = { Text(loc.string("ui_mark_prayed")) },
                            leadingIcon = { Icon(Icons.Filled.Verified, null) },
                            onClick = { moreOpen = false; confirmOutsideApp = true },
                        )
                        // The language of the app and of all prayers – a second menu in the same place
                        DropdownMenuItem(
                            text = { Text(loc.languageLabel()) },
                            leadingIcon = { Icon(Icons.Filled.Language, null) },
                            trailingIcon = { Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null) },
                            onClick = { moreOpen = false; languageOpen = true },
                        )
                    }
                    PrayDropdownMenu(expanded = languageOpen, onDismissRequest = { languageOpen = false }) {
                        MenuHeader(loc.languageLabel())
                        LanguageItems(loc) { languageOpen = false }
                    }
                }
            },
        ) { modifier ->
            Column(
                modifier.fillMaxSize().navigationBarsPadding().padding(bottom = 12.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Header(session, step, index, loc) { showStepPicker = true }
                intentionText?.let { ChosenIntentionLabel(loc, it) }

                step.beadTotal?.let { total -> BeadTracker(total, step.beadFilled, session.tint) }

                HorizontalPager(
                state = pager,
                // A tap on the text goes on – easier than aiming at the button or swiping
                modifier = Modifier.weight(1f).then(
                    if (settings.tapToAdvance) Modifier.pointerInput(Unit) {
                        detectTapGestures { if (editing == null) { if (pager.currentPage == lastIndex) finish(outsideApp = false) else goTo(pager.currentPage + 1) } }
                    } else Modifier
                ),
                beyondViewportPageCount = 1,
            ) { page ->
                    StepCard(session.steps[page], session, loc) { step ->
                        val parts = loc.hailMaryParts(step, session) ?: return@StepCard false
                        // Reads the version, so the card redraws after writing an own addition
                        key(ownVersion, runSeed) {
                            HailMaryWithAddition(step, session, loc, additions, runSeed, parts,
                                onEdit = { editing = step.additionKey })
                        }
                        true
                    }
                }

                Row(Modifier.padding(horizontal = 20.dp), horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    // Back on glass, next in the prayer color – as on iOS
                    GlassSurface(
                        modifier = Modifier.weight(1f).height(56.dp),
                        shape = RoundedCornerShape(50),
                        onClick = { if (index > 0) goTo(index - 1) },
                    ) {
                        Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                            Icon(Icons.AutoMirrored.Filled.KeyboardArrowLeft, contentDescription = loc.string("ui_back"),
                                tint = MaterialTheme.colorScheme.onSurface.copy(alpha = if (index > 0) 1f else 0.3f))
                        }
                    }
                    Button(
                        onClick = { if (isLast) finish(outsideApp = false) else goTo(index + 1) },
                        modifier = Modifier.weight(1f).height(56.dp),
                        colors = ButtonDefaults.buttonColors(containerColor = session.tint, contentColor = Color.White),
                    ) {
                        if (isLast) {
                            Icon(Icons.Filled.Check, contentDescription = null)
                            Spacer(Modifier.size(6.dp))
                            Text(loc.string("ui_finish"), fontWeight = FontWeight.SemiBold)
                        } else {
                            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = loc.string("ui_next"))
                        }
                    }
                }
            }
        }
    }

    if (counting) {
        BeadCounterScreen(session, index, loc,
            onMove = { page -> scope.launch { pager.scrollToPage(page) } },
            onFinish = {
                counting = false
                finish(outsideApp = false)
            },
            onClose = { counting = false })
    }

    if (showStepPicker) {
        StepPicker(session, index, loc, onDismiss = { showStepPicker = false }) { page ->
            showStepPicker = false
            goTo(page)
        }
    }

    editing?.let { key ->
        val step = session.steps.first { it.additionKey == key }
        AdditionEditor(
            first = loc.hailMaryParts(step, session)?.first.orEmpty(),
            initial = additions.own(key, session.id, runSeed),
            suggestion = additions.hint(key, session, loc, runSeed),
            tint = session.tint,
            loc = loc,
            onClose = { editing = null },
        ) { text ->
            additions.setOwn(text, key, session.id, runSeed)
            ownVersion++
            editing = null
        }
    }

    if (showNoVoice) {
        PrayAlertDialog(
            onDismissRequest = { showNoVoice = false },
            // Latin has its own message – there is no Latin voice to download
            title = { Text(loc.string(if (language == AppLanguage.LATIN) "ui_no_voice_latin_title" else "ui_no_voice_title")) },
            text = { Text(loc.string(if (language == AppLanguage.LATIN) "ui_no_voice_latin_message" else "ui_no_voice_message")) },
            confirmButton = { TextButton(onClick = { showNoVoice = false }) { Text(loc.string("ui_done")) } },
        )
    }

    if (confirmOutsideApp) {
        PrayAlertDialog(
            onDismissRequest = { confirmOutsideApp = false },
            title = { Text(loc.string("ui_mark_prayed_title")) },
            text = { Text(loc.string("ui_mark_prayed_message")) },
            confirmButton = {
                TextButton(onClick = {
                    confirmOutsideApp = false
                    finish(outsideApp = true)
                }) { Text(loc.string("ui_mark_prayed_confirm")) }
            },
            dismissButton = { TextButton(onClick = { confirmOutsideApp = false }) { Text(loc.string("ui_cancel")) } },
        )
    }
}

/** The screen stays on while praying */
@Composable
private fun KeepScreenOn() {
    val window = (LocalContext.current as? Activity)?.window
    DisposableEffect(window) {
        window?.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        onDispose { window?.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON) }
    }
}

// MARK: Header

@Composable
private fun Header(session: PrayerSession, step: PrayerStep, index: Int, loc: Localizer, onOpenSteps: () -> Unit) {
    fun content(key: String) = loc.string(key, session.domain)
    val set = session.mysterySet

    GlassCard(Modifier.fillMaxWidth().padding(horizontal = 20.dp), tint = session.tint) {
        Column(Modifier.padding(18.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(loc.title(session.titleKey), style = MaterialTheme.typography.titleSmall, modifier = Modifier.weight(1f))
                // Tapping the counter opens the step list
                Row(
                    Modifier
                        .background(MaterialTheme.colorScheme.onSurface.copy(alpha = 0.08f), CircleShape)
                        .clickable(onClick = onOpenSteps)
                        .padding(horizontal = 10.dp, vertical = 4.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text("${index + 1} / ${session.steps.size}", style = MaterialTheme.typography.titleSmall)
                    Icon(Icons.Filled.KeyboardArrowDown, contentDescription = loc.string("ui_go_to_step"),
                        modifier = Modifier.size(16.dp))
                }
            }
            if (set != null) {
                Text(content(set.titleKey).uppercase(), style = MaterialTheme.typography.labelMedium,
                    color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.7f))
            }
            step.decade?.let { decade ->
                Text(
                    if (set != null) "$decade. ${content(set.mysteryKey(decade))}" else "$decade / 5",
                    style = MaterialTheme.typography.bodyLarge,
                    fontWeight = FontWeight.SemiBold,
                    maxLines = 2,
                )
                if (set != null) Fruit("${content("ui_fruit")}: ${content(set.fruitKey(decade))}")
            }
            LinearProgressIndicator(
                progress = { (index + 1).toFloat() / session.steps.size },
                modifier = Modifier.fillMaxWidth(),
                color = MaterialTheme.colorScheme.primary,
            )
        }
    }
}

@Composable
private fun Fruit(text: String) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Icon(Icons.Filled.Eco, contentDescription = null, modifier = Modifier.size(16.dp))
        Text(" $text", style = MaterialTheme.typography.bodySmall, maxLines = 2)
    }
}

// MARK: One card

@Composable
private fun StepCard(
    step: PrayerStep,
    session: PrayerSession,
    loc: Localizer,
    /** Draws the Hail Mary with its addition; returns false when the step has none */
    hailMaryWithAddition: @Composable (PrayerStep) -> Boolean,
) {
    fun content(key: String) = loc.string(key, session.domain)
    val announcement = step.isAnnouncement

    GlassCard(Modifier.fillMaxSize().padding(horizontal = 20.dp)) {
        Column(
            Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(24.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            if (step.isOptional) Chip(loc.string("ui_optional"))
            if (announcement && step.decade != null) Chip("${step.decade} / 5")

            Text(
                content(step.titleKey),
                style = prayerStyle(if (announcement) MaterialTheme.typography.headlineMedium else MaterialTheme.typography.headlineSmall,
                    FontWeight.Bold),
                textAlign = TextAlign.Center,
            )
            val set = session.mysterySet
            if (announcement && step.decade != null && set != null) {
                Box(Modifier.background(session.tint.copy(alpha = 0.35f), CircleShape).padding(horizontal = 14.dp, vertical = 6.dp)) {
                    Fruit("${content("ui_fruit")}: ${content(set.fruitKey(step.decade))}")
                }
            }
            if (!hailMaryWithAddition(step)) Text(
                loc.stepBody(step, session),
                style = prayerStyle(
                    if (announcement) MaterialTheme.typography.bodyLarge.copy(lineHeight = MaterialTheme.typography.bodyLarge.lineHeight * 1.25)
                    else MaterialTheme.typography.titleLarge.copy(lineHeight = MaterialTheme.typography.titleLarge.lineHeight * 1.3)
                ),
                textAlign = TextAlign.Center,
            )
        }
    }
}

@Composable
private fun Chip(text: String) {
    Text(
        text,
        style = MaterialTheme.typography.labelMedium,
        modifier = Modifier
            .background(MaterialTheme.colorScheme.onSurface.copy(alpha = 0.08f), CircleShape)
            .padding(horizontal = 12.dp, vertical = 5.dp),
    )
}

// MARK: Beads

@Composable
fun BeadTracker(count: Int, filled: Int, tint: Color, showsCount: Boolean = true) {
    Column(
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(4.dp),
        // TalkBack reads "4 / 10" instead of each bead
        modifier = Modifier.clearAndSetSemantics { contentDescription = "$filled / $count" },
    ) {
        Beads(count, filled, tint)
        // "4 / 10" under the beads (the counting mode shows its own large number)
        if (showsCount) {
            Text("$filled / $count", style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.SemiBold,
                color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.7f))
        }
    }
}

@Composable
private fun Beads(count: Int, filled: Int, tint: Color) {
    Row(horizontalArrangement = Arrangement.spacedBy(5.dp), modifier = Modifier.padding(vertical = 4.dp)) {
        for (number in 1..count) {
            val isDone = number <= filled
            val scale by animateFloatAsState(if (number == filled) 1.25f else 1f, label = "bead")
            Box(
                Modifier
                    .size(24.dp)
                    .scale(scale)
                    .background(if (isDone) tint else Color.Transparent, CircleShape)
                    .border(1.dp, if (isDone) tint else MaterialTheme.colorScheme.onSurface.copy(alpha = 0.3f), CircleShape),
            )
        }
    }
}

// MARK: Step list

/** All prayer steps in sections; tapping one jumps to that step */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun StepPicker(session: PrayerSession, current: Int, loc: Localizer, onDismiss: () -> Unit, onSelect: (Int) -> Unit) {
    // Rows: section headers and steps, scrolled to the current step
    val rows = remember(session) {
        session.sections.flatMap { section -> listOf<Any>(section.kind) + section.steps }
    }
    val listState = rememberLazyListState(
        initialFirstVisibleItemIndex = (rows.indexOfFirst { it is PrayerStep && it.id == current } - 3).coerceAtLeast(0),
    )

    PraySheet(onDismissRequest = onDismiss) {
        Text(
            loc.string("ui_go_to_step"),
            style = MaterialTheme.typography.titleMedium,
            modifier = Modifier.padding(horizontal = 20.dp, vertical = 8.dp),
        )
        LazyColumn(state = listState) {
            items(rows) { row ->
                if (row is PrayerStep) {
                    StepRow(row, session, current, loc) { onSelect(row.id) }
                } else {
                    Text(
                        loc.sectionTitle(row as marekr.pray.StepSection.Kind, session),
                        style = MaterialTheme.typography.labelLarge,
                        color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.6f),
                        modifier = Modifier.padding(start = 20.dp, end = 20.dp, top = 16.dp, bottom = 6.dp),
                    )
                }
            }
        }
    }
}

@Composable
private fun StepRow(step: PrayerStep, session: PrayerSession, current: Int, loc: Localizer, onClick: () -> Unit) {
    val isCurrent = step.id == current
    val isDone = step.id < current
    Row(
        Modifier
            .fillMaxWidth()
            .background(if (isCurrent) session.tint.copy(alpha = 0.25f) else Color.Transparent, RoundedCornerShape(12.dp))
            .clickable(onClick = onClick)
            .padding(horizontal = 20.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Icon(
            when {
                isCurrent -> Icons.AutoMirrored.Filled.ArrowForward
                isDone -> Icons.Filled.CheckCircle
                else -> Icons.Filled.RadioButtonUnchecked
            },
            contentDescription = null,
            tint = if (isCurrent || isDone) session.tint else MaterialTheme.colorScheme.onSurface.copy(alpha = 0.4f),
        )
        Column(Modifier.weight(1f)) {
            Text(loc.string(step.titleKey, session.domain), fontWeight = if (isCurrent) FontWeight.SemiBold else FontWeight.Normal)
            session.beadLabel(step)?.let {
                Text(it, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.6f))
            }
        }
        Text("${step.id + 1}", style = MaterialTheme.typography.labelMedium,
            color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.6f))
    }
}
