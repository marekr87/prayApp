package marekr.pray.ui

import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.AlertDialogDefaults
import androidx.compose.material3.BasicAlertDialog
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.MenuDefaults
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.ProvideTextStyle
import androidx.compose.material3.Surface
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.DpOffset
import androidx.compose.ui.unit.dp
import marekr.pray.AppPalette

/** The chosen color palette – dialogs, sheets and menus are separate windows and apply it themselves */
val LocalPalette = staticCompositionLocalOf { AppPalette.COLOR }

/** The grayscale or sand palette for a window of its own (the main screen gets it from PrayTheme) */
@Composable
fun Modifier.appPalette(): Modifier = paletteFilter(LocalPalette.current, LocalDarkTheme.current)

/** The same color the palette filter turns `color` into – for window backgrounds the filter cannot reach */
@Composable
fun paletteColor(color: Color): Color {
    val palette = LocalPalette.current
    if (palette == AppPalette.COLOR) return color
    val (shadow, highlight) = paletteTones(palette, LocalDarkTheme.current)
    val luminance = 0.299f * color.red + 0.587f * color.green + 0.114f * color.blue
    return Color(
        shadow[0] + (highlight[0] - shadow[0]) * luminance,
        shadow[1] + (highlight[1] - shadow[1]) * luminance,
        shadow[2] + (highlight[2] - shadow[2]) * luminance,
        color.alpha,
    )
}

/**
 * An alert dialog with the same slots as Material's AlertDialog, drawn through the app palette.
 * Long text scrolls inside the dialog.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PrayAlertDialog(
    onDismissRequest: () -> Unit,
    confirmButton: @Composable () -> Unit,
    modifier: Modifier = Modifier,
    dismissButton: (@Composable () -> Unit)? = null,
    icon: (@Composable () -> Unit)? = null,
    title: (@Composable () -> Unit)? = null,
    text: (@Composable () -> Unit)? = null,
) {
    BasicAlertDialog(onDismissRequest, modifier) {
        Surface(
            modifier = Modifier.appPalette(),
            shape = AlertDialogDefaults.shape,
            color = AlertDialogDefaults.containerColor,
            tonalElevation = AlertDialogDefaults.TonalElevation,
        ) {
            Column(Modifier.padding(24.dp)) {
                icon?.let {
                    CompositionLocalProvider(LocalContentColor provides AlertDialogDefaults.iconContentColor) {
                        Box(Modifier.align(Alignment.CenterHorizontally).padding(bottom = 16.dp)) { it() }
                    }
                }
                title?.let {
                    CompositionLocalProvider(LocalContentColor provides AlertDialogDefaults.titleContentColor) {
                        ProvideTextStyle(MaterialTheme.typography.headlineSmall) {
                            Box(Modifier.align(if (icon == null) Alignment.Start else Alignment.CenterHorizontally)
                                .padding(bottom = 16.dp)) { it() }
                        }
                    }
                }
                text?.let {
                    CompositionLocalProvider(LocalContentColor provides AlertDialogDefaults.textContentColor) {
                        ProvideTextStyle(MaterialTheme.typography.bodyMedium) {
                            Box(Modifier.weight(1f, fill = false).align(Alignment.Start).padding(bottom = 24.dp)) { it() }
                        }
                    }
                }
                Row(Modifier.align(Alignment.End), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    dismissButton?.invoke()
                    confirmButton()
                }
            }
        }
    }
}

/** A bottom sheet drawn through the app palette (its own background and handle, so the filter covers them) */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PraySheet(onDismissRequest: () -> Unit, content: @Composable ColumnScope.() -> Unit) {
    ModalBottomSheet(
        onDismissRequest = onDismissRequest,
        sheetState = rememberModalBottomSheetState(),
        containerColor = Color.Transparent,
        tonalElevation = 0.dp,
        dragHandle = null,
    ) {
        Surface(
            modifier = Modifier.fillMaxWidth().appPalette(),
            shape = RoundedCornerShape(topStart = 28.dp, topEnd = 28.dp),
            color = MaterialTheme.colorScheme.surfaceContainerLow,
        ) {
            Column(Modifier.navigationBarsPadding()) {
                Box(
                    Modifier
                        .align(Alignment.CenterHorizontally)
                        .padding(vertical = 16.dp)
                        .size(32.dp, 4.dp)
                        .background(MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.4f), CircleShape),
                )
                content()
            }
        }
    }
}

/** A dropdown menu drawn through the app palette */
@Composable
fun PrayDropdownMenu(
    expanded: Boolean,
    onDismissRequest: () -> Unit,
    modifier: Modifier = Modifier,
    offset: DpOffset = DpOffset(0.dp, 0.dp),
    scrollState: ScrollState = rememberScrollState(),
    content: @Composable ColumnScope.() -> Unit,
) {
    DropdownMenu(
        expanded = expanded,
        onDismissRequest = onDismissRequest,
        modifier = modifier.appPalette(),
        offset = offset,
        scrollState = scrollState,
        containerColor = paletteColor(MenuDefaults.containerColor),
        content = content,
    )
}
