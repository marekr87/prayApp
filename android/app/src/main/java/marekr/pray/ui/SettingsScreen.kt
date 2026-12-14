package marekr.pray.ui

import androidx.compose.material3.Slider
import androidx.compose.ui.unit.sp
import androidx.compose.material.icons.automirrored.filled.DirectionsRun
import androidx.compose.material.icons.automirrored.filled.DirectionsWalk
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import marekr.pray.AccessibilityKeys
import marekr.pray.LocalPrayerText
import marekr.pray.PrayerText
import marekr.pray.prayerStyle
import kotlin.math.roundToInt
import androidx.compose.foundation.background
import androidx.compose.foundation.Image
import androidx.compose.foundation.border
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import marekr.pray.AppIconChoice
import marekr.pray.R
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.HelpOutline
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.Check
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TimePicker
import androidx.compose.material3.rememberTimePickerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import marekr.pray.AppAppearance
import marekr.pray.AppFont
import marekr.pray.AppLanguage
import marekr.pray.AppPalette
import marekr.pray.LanguageDomain
import marekr.pray.Localizer
import marekr.pray.PrayerSound
import marekr.pray.Settings
import marekr.pray.SoundPlayer
import java.time.LocalTime
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle
import java.util.Locale

private val SETTINGS_TINT = Color(0.40f, 0.55f, 0.90f)

/** Hooks for the notification switches – asking for permission and rescheduling (set up by the activity) */
class ReminderControls(
    /** Asks for permission if needed; the callback gets whether notifications are allowed */
    val requestPermission: (onResult: (Boolean) -> Unit) -> Unit,
    val reschedule: () -> Unit,
)

@Composable
fun SettingsScreen(
    loc: Localizer,
    settings: Settings,
    reminders: ReminderControls,
    onGuide: () -> Unit,
    onBack: () -> Unit,
) {
    val context = LocalContext.current
    var confirmDefaults by remember { mutableStateOf(false) }
    var confirmFactory by remember { mutableStateOf(false) }
    var permissionDenied by remember { mutableStateOf(false) }
    var lockScreenDenied by remember { mutableStateOf(false) }
    val version = remember {
        runCatching { context.packageManager.getPackageInfo(context.packageName, 0).versionName }.getOrNull() ?: "1.0"
    }

    /** Turning a reminder on asks for permission; without it the switch goes back off */
    fun toggleReminder(on: Boolean, set: (Boolean) -> Unit) {
        if (!on) {
            set(false)
            reminders.reschedule()
            return
        }
        reminders.requestPermission { granted ->
            permissionDenied = !granted
            set(granted)
            reminders.reschedule()
        }
    }

    TintedScreen(SETTINGS_TINT, onBack) { modifier ->
        Column(
            modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp).padding(bottom = 30.dp),
            verticalArrangement = Arrangement.spacedBy(18.dp),
        ) {
            Text(loc.title("text_settings"), style = MaterialTheme.typography.headlineMedium, fontWeight = FontWeight.Bold)

            Group(loc.title("text_language"), footer = loc.string("ui_defaults_hint")) {
                LanguageDomain.entries.forEachIndexed { index, domain ->
                    if (index > 0) RowDivider()
                    // The system language first, under "System"
                    ChoiceRow(loc.title(domain.titleKey), AppLanguage.ordered(loc.defaultLanguage), loc.language(domain), { it.nativeName },
                        firstHeader = loc.string("ui_appearance_system")) {
                        loc.select(it, domain)
                        if (domain == LanguageDomain.APP) reminders.reschedule()
                    }
                }
                RowDivider()
                val allDefault = LanguageDomain.entries.all { loc.language(it) == loc.defaultLanguage }
                ActionRow(loc.string("ui_default_language"), destructive = true, enabled = !allDefault) { confirmDefaults = true }
            }

            Group(loc.string("ui_notifications"),
                footer = if (permissionDenied) loc.string("ui_notifications_denied")
                    else "${loc.string("ui_unfinished_hint")}\n${loc.string("ui_angelus_hint")}\n${loc.string("ui_saint_reminder_hint")}") {
                SwitchRow(loc.string("ui_daily_reminder"), settings.dailyOn) { toggleReminder(it) { on -> settings.dailyOn = on } }
                if (settings.dailyOn) {
                    TimeRow(loc, settings.dailyTime) { settings.dailyTime = it; reminders.reschedule() }
                }
                RowDivider()
                SwitchRow(loc.string("ui_unfinished_reminder"), settings.unfinishedOn) {
                    toggleReminder(it) { on -> settings.unfinishedOn = on }
                }
                if (settings.unfinishedOn) {
                    TimeRow(loc, settings.unfinishedTime) { settings.unfinishedTime = it; reminders.reschedule() }
                }
                RowDivider()
                SwitchRow(loc.string("ui_angelus_reminder"), settings.angelusOn) {
                    toggleReminder(it) { on -> settings.angelusOn = on }
                }
                if (settings.angelusOn) {
                    TimeRow(loc, settings.angelusTime) { settings.angelusTime = it; reminders.reschedule() }
                }
                RowDivider()
                // The saints of the collection on their memorials
                SwitchRow(loc.string("ui_saint_reminder"), settings.saintOn) {
                    toggleReminder(it) { on -> settings.saintOn = on }
                }
                if (settings.saintOn) {
                    TimeRow(loc, settings.saintTime) { settings.saintTime = it; reminders.reschedule() }
                }
            }

            Group(loc.title("text_theme")) {
                ChoiceRow(loc.title("text_theme"), AppAppearance.entries, settings.appearance, { loc.string(it.titleKey) }) {
                    settings.appearance = it
                }
                RowDivider()
                ChoiceRow(loc.string("ui_palette"), AppPalette.entries, settings.palette, { loc.string(it.titleKey) }) {
                    settings.palette = it
                }
                RowDivider()
                IconChooser(loc, settings.appIcon) { settings.appIcon = it }
            }

            Group(footer = loc.string("ui_font_hint")) {
                // Every font shown on a line of a prayer
                Text(loc.string("ui_font"), modifier = Modifier.padding(start = 16.dp, top = 14.dp, bottom = 4.dp),
                    fontWeight = FontWeight.SemiBold)
                AppFont.entries.forEach { option ->
                    val family = when (option) {
                        AppFont.SYSTEM -> FontFamily.Default
                        AppFont.SERIF -> FontFamily.Serif
                        AppFont.MONOSPACED -> FontFamily.Monospace
                    }
                    Row(Modifier.fillMaxWidth().clickable { settings.font = option }.padding(horizontal = 16.dp, vertical = 10.dp),
                        verticalAlignment = Alignment.CenterVertically) {
                        Column(Modifier.weight(1f)) {
                            Text(loc.string(option.titleKey), fontFamily = family, fontWeight = FontWeight.SemiBold)
                            Text(loc.string("holy_father_prayer", LanguageDomain.ROSARY), fontFamily = family, maxLines = 2,
                                style = MaterialTheme.typography.bodySmall, color = secondaryText())
                        }
                        if (option == settings.font) Icon(Icons.Filled.Check, contentDescription = null, tint = SETTINGS_TINT)
                    }
                }
            }

            // For people who see or hear less, or find small buttons hard – on top of the system settings
            Group(loc.string("ui_accessibility"), footer = loc.string("ui_accessibility_hint")) {
                SliderRow(loc.string("ui_prayer_text_size"), settings.textScale, AccessibilityKeys.TEXT_SCALE_RANGE, 22,
                    "${(settings.textScale * 100).roundToInt()} %", settings.haptics,
                    { SliderLetter(13.sp) }, { SliderLetter(22.sp) }) { settings.textScale = it }
                // A sample: the beginning of the Hail Mary in the language of the rosary
                CompositionLocalProvider(LocalPrayerText provides PrayerText(settings.textScale, settings.boldText)) {
                    Text(loc.string("hail_mary_prayer", LanguageDomain.ROSARY).substringBefore(","),
                        style = prayerStyle(MaterialTheme.typography.titleLarge),
                        modifier = Modifier.padding(horizontal = 16.dp).padding(bottom = 8.dp).clearAndSetSemantics {})
                }
                RowDivider()
                SwitchRow(loc.string("ui_reading_mode"), settings.readingMode) { settings.readingMode = it }
                RowDivider()
                SwitchRow(loc.string("ui_bold_prayers"), settings.boldText) { settings.boldText = it }
                RowDivider()
                SwitchRow(loc.string("ui_tap_to_advance"), settings.tapToAdvance) { settings.tapToAdvance = it }
                RowDivider()
                SliderRow(loc.string("ui_speech_rate"), settings.speechRate, AccessibilityKeys.SPEECH_RATE_RANGE, 9,
                    "${(settings.speechRate * 100).roundToInt()} %", settings.haptics,
                    { SliderIcon(Icons.AutoMirrored.Filled.DirectionsWalk) }, { SliderIcon(Icons.AutoMirrored.Filled.DirectionsRun) }) { settings.speechRate = it }
                RowDivider()
                SwitchRow(loc.string("ui_auto_read"), settings.autoRead) { settings.autoRead = it }
            }

            Group(footer = loc.string(if (lockScreenDenied) "ui_notifications_denied" else "ui_lock_screen_hint")) {
                SwitchRow(loc.string("ui_lock_screen"), settings.lockScreen) { on ->
                    if (!on) {
                        settings.lockScreen = false
                        lockScreenDenied = false
                    } else {
                        reminders.requestPermission { granted ->
                            lockScreenDenied = !granted
                            settings.lockScreen = granted
                        }
                    }
                }
            }

            Group(footer = loc.string("ui_sounds_hint")) {
                SwitchRow(loc.title("text_haptic"), settings.haptics) { settings.haptics = it }
                RowDivider()
                SwitchRow(loc.string("ui_sounds"), settings.sounds) {
                    settings.sounds = it
                    // When turned on, a sample of how the sounds sound: a click and the bell
                    if (it) SoundPlayer.play(listOf(PrayerSound.CLICK, PrayerSound.DECADE_END))
                }
            }

            Group {
                ActionRow(loc.string("ui_factory_reset"), destructive = true) { confirmFactory = true }
            }

            Group(loc.title("text_about")) {
                Row(Modifier.fillMaxWidth().clickable(onClick = onGuide).padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.AutoMirrored.Filled.HelpOutline, contentDescription = null)
                    Text("  ${loc.string("ui_guide")}", modifier = Modifier.weight(1f))
                    Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null, tint = secondaryText())
                }
                RowDivider()
                Row(Modifier.fillMaxWidth().padding(16.dp)) {
                    Text("Pray", modifier = Modifier.weight(1f))
                    Text(version, color = secondaryText())
                }
            }
        }
    }

    if (confirmDefaults) {
        Confirm(loc.string("ui_default_language_question"), null, loc.string("ui_default_language"), loc,
            onDismiss = { confirmDefaults = false }) {
            loc.resetLanguages()
            reminders.reschedule()
        }
    }
    if (confirmFactory) {
        Confirm(loc.string("ui_factory_reset_title"), loc.string("ui_factory_reset_message"), loc.string("ui_factory_reset"), loc,
            onDismiss = { confirmFactory = false }) {
            settings.restoreFactory(loc)
            reminders.reschedule()
        }
    }
}

// MARK: - Guide

/** Briefly, what is where and how it works (in the app language) */
@Composable
fun GuideScreen(loc: Localizer, onBack: () -> Unit) {
    val sections = listOf("home", "rosary", "additions", "praying", "finish", "outside", "chaplet", "pompeian", "rose", "litany", "viacrucis",
        "challenges", "voice", "accessibility", "intentions", "widget", "shortcuts", "history", "achievements", "saints", "year", "liturgy",
        "languages", "appearance", "sounds", "lockscreen", "notifications", "settings", "privacy")
    TintedScreen(SETTINGS_TINT, onBack) { modifier ->
        Column(
            modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp).padding(bottom = 30.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Text(loc.string("ui_guide"), style = MaterialTheme.typography.headlineLarge, fontWeight = FontWeight.Bold)
            sections.forEach { key ->
                GlassCard(Modifier.fillMaxWidth(), tint = SETTINGS_TINT) {
                    Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text(loc.string("guide_${key}_t"), style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
                        Text(loc.string("guide_${key}_b"), style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.85f))
                    }
                }
            }
        }
    }
}

// MARK: - Pieces

@Composable
private fun secondaryText() = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.65f)

@Composable
private fun Group(header: String? = null, footer: String? = null, content: @Composable ColumnScope.() -> Unit) {
    Column {
        if (header != null) {
            Text(header.uppercase(), style = MaterialTheme.typography.labelMedium, color = secondaryText(),
                modifier = Modifier.padding(start = 16.dp, bottom = 6.dp))
        }
        GlassCard(Modifier.fillMaxWidth()) { Column(content = content) }
        if (footer != null) {
            Text(footer, style = MaterialTheme.typography.bodySmall, color = secondaryText(),
                modifier = Modifier.padding(start = 16.dp, end = 16.dp, top = 6.dp))
        }
    }
}

/** The Home Screen icon: the four icons side by side, the chosen one ringed */
@Composable
private fun IconChooser(loc: Localizer, selected: AppIconChoice, onSelect: (AppIconChoice) -> Unit) {
    Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Text(loc.string("ui_icon"))
        Row(Modifier.fillMaxWidth()) {
            AppIconChoice.entries.forEach { option ->
                val isSelected = option == selected
                Column(
                    Modifier
                        .weight(1f)
                        .clickable { onSelect(option) }
                        .semantics { this.selected = isSelected },
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    Box(
                        Modifier
                            .size(62.dp)
                            .border(2.5.dp, if (isSelected) MaterialTheme.colorScheme.primary else Color.Transparent, CircleShape)
                            .padding(4.dp)
                            .clip(CircleShape),
                    ) {
                        // The picture fills 108dp of which launchers show the middle 72dp – the same here
                        Image(
                            painterResource(option.preview),
                            contentDescription = null,
                            contentScale = ContentScale.Crop,
                            modifier = Modifier.fillMaxSize().graphicsLayer(scaleX = 1.5f, scaleY = 1.5f),
                        )
                    }
                    Text(
                        loc.string(option.titleKey),
                        style = MaterialTheme.typography.labelMedium,
                        color = if (isSelected) MaterialTheme.colorScheme.onSurface else secondaryText(),
                        maxLines = 1,
                    )
                }
            }
        }
    }
}

/** Picture of the icon for the choice in settings */
private val AppIconChoice.preview: Int
    get() = when (this) {
        AppIconChoice.PURPLE -> R.mipmap.ic_launcher_purple_full
        AppIconChoice.LIGHT -> R.mipmap.ic_launcher_light_full
        AppIconChoice.SAND -> R.mipmap.ic_launcher_sand_full
        AppIconChoice.GRAY -> R.mipmap.ic_launcher_gray_full
    }

@Composable
private fun RowDivider() = HorizontalDivider(Modifier.padding(start = 16.dp), color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.1f))

@Composable
private fun SwitchRow(label: String, checked: Boolean, onChange: (Boolean) -> Unit) {
    Row(Modifier.fillMaxWidth().clickable { onChange(!checked) }.padding(horizontal = 16.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically) {
        Text(label, modifier = Modifier.weight(1f))
        Switch(checked, onChange)
    }
}

/** A setting with a slider and its value, e.g. "Prayer text size 120 %" */
@Composable
private fun SliderRow(label: String, value: Float, range: ClosedFloatingPointRange<Float>, steps: Int, valueText: String,
                      haptics: Boolean, start: @Composable () -> Unit, end: @Composable () -> Unit,
                      onChange: (Float) -> Unit) {
    Column(Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 8.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(label, modifier = Modifier.weight(1f))
            Text(valueText, color = secondaryText())
        }
        // Like iOS: a small and a large letter (or a walker and a runner) at the ends
        PraySlider(value, onChange, range, steps, label, valueText, start, end, haptics)
    }
}

@Composable
private fun ActionRow(label: String, destructive: Boolean = false, enabled: Boolean = true, onClick: () -> Unit) {
    val color = when {
        !enabled -> secondaryText().copy(alpha = 0.4f)
        destructive -> MaterialTheme.colorScheme.error
        else -> MaterialTheme.colorScheme.onSurface
    }
    Text(label, color = color, modifier = Modifier.fillMaxWidth().clickable(enabled = enabled, onClick = onClick).padding(16.dp))
}

@Composable
private fun <T> ChoiceRow(
    label: String,
    options: List<T>,
    selected: T,
    title: (T) -> String,
    /** A header above the first option, which is then set apart from the rest by a divider */
    firstHeader: String? = null,
    onSelect: (T) -> Unit,
) {
    var open by remember { mutableStateOf(false) }
    Box {
        Row(Modifier.fillMaxWidth().clickable { open = true }.padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(label, modifier = Modifier.weight(1f))
            Text(title(selected), color = secondaryText())
        }
        PrayDropdownMenu(expanded = open, onDismissRequest = { open = false }, modifier = Modifier.align(Alignment.CenterEnd)) {
            options.forEachIndexed { index, option ->
                if (firstHeader != null && index == 0) MenuHeader(firstHeader)
                if (firstHeader != null && index == 1) HorizontalDivider()
                DropdownMenuItem(
                    text = { Text(title(option)) },
                    trailingIcon = { if (option == selected) Icon(Icons.Filled.Check, contentDescription = null) },
                    onClick = {
                        onSelect(option)
                        open = false
                    },
                )
            }
        }
    }
}

/** The time of a reminder (seconds since midnight) with a clock to change it */
@Composable
fun ReminderTimeRow(loc: Localizer, seconds: Int, onChange: (Int) -> Unit) = TimeRow(loc, seconds, onChange)

@Composable
private fun TimeRow(loc: Localizer, seconds: Int, onChange: (Int) -> Unit) {
    var open by remember { mutableStateOf(false) }
    val time = LocalTime.ofSecondOfDay(seconds.toLong())
    Row(Modifier.fillMaxWidth().clickable { open = true }.padding(horizontal = 16.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically) {
        Text(loc.string("ui_time"), modifier = Modifier.weight(1f))
        Text(
            time.format(DateTimeFormatter.ofLocalizedTime(FormatStyle.SHORT).withLocale(Locale.forLanguageTag(loc.language.code))),
            modifier = Modifier.background(MaterialTheme.colorScheme.onSurface.copy(alpha = 0.08f), CircleShape)
                .padding(horizontal = 12.dp, vertical = 5.dp),
        )
    }
    if (open) {
        val state = rememberTimePickerState(time.hour, time.minute, is24Hour = android.text.format.DateFormat.is24HourFormat(LocalContext.current))
        PrayAlertDialog(
            onDismissRequest = { open = false },
            text = { TimePicker(state) },
            confirmButton = {
                TextButton(onClick = {
                    onChange(state.hour * 3600 + state.minute * 60)
                    open = false
                }) { Text(loc.string("ui_done")) }
            },
            dismissButton = { TextButton(onClick = { open = false }) { Text(loc.string("ui_cancel")) } },
        )
    }
}

@Composable
private fun Confirm(title: String, message: String?, action: String, loc: Localizer, onDismiss: () -> Unit, onConfirm: () -> Unit) {
    PrayAlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(title) },
        text = message?.let { { Text(it) } },
        confirmButton = {
            TextButton(onClick = {
                onConfirm()
                onDismiss()
            }) { Text(action, color = MaterialTheme.colorScheme.error) }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text(loc.string("ui_cancel")) } },
    )
}
