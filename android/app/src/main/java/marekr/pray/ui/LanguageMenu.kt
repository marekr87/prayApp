package marekr.pray.ui

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Language
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import marekr.pray.AppLanguage
import marekr.pray.Localizer

// MARK: - Language of the app, on every screen

/** The localizer for screens that show the globe next to their other buttons (TintedScreen) */
val LocalLocalizer = staticCompositionLocalOf<Localizer?> { null }

/** "Język: Polski" – clear also inside the prayer's "…" menu */
fun Localizer.languageLabel(): String = "${title("text_language")}: ${language.nativeName}"

/**
 * The globe: one choice changes the language of the app and of all prayers (separate languages are
 * in Settings). On Home it shows the language name; on the other screens only the globe, next to
 * the other buttons – never in place of the back button.
 */
@Composable
fun LanguageMenu(loc: Localizer, showsName: Boolean = true) {
    var open by remember { mutableStateOf(false) }
    Box {
        if (showsName) {
            TextButton(onClick = { open = true }) {
                Icon(Icons.Filled.Language, contentDescription = loc.title("text_language"))
                Spacer(Modifier.size(6.dp))
                Text(loc.language.nativeName, color = MaterialTheme.colorScheme.onBackground)
            }
        } else {
            IconButton(onClick = { open = true }) {
                Icon(Icons.Filled.Language, contentDescription = loc.title("text_language"))
            }
        }
        PrayDropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            LanguageItems(loc) { open = false }
        }
    }
}

/** The languages: the system language first, under "System" (like the system theme), then the rest */
@Composable
fun ColumnScope.LanguageItems(loc: Localizer, onChosen: () -> Unit) {
    AppLanguage.ordered(loc.defaultLanguage).forEachIndexed { index, language ->
        if (index == 0) MenuHeader(loc.string("ui_appearance_system"))
        if (index == 1) HorizontalDivider()
        DropdownMenuItem(
            text = { Text(language.nativeName) },
            trailingIcon = {
                if (language == loc.language && loc.usesSingleLanguage) Icon(Icons.Filled.Check, null)
            },
            onClick = {
                loc.selectAll(language)
                onChosen()
            },
        )
    }
}
