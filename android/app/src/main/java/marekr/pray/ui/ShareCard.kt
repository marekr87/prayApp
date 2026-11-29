package marekr.pray.ui

import android.content.ClipData
import android.content.Context
import android.content.Intent
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.requiredSize
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.compose.ui.graphics.layer.GraphicsLayer
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.rememberGraphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.FileProvider
import java.io.File

/**
 * The image for sharing – the same square card as on iOS: the prayer or achievement icon,
 * a title, a subtitle, a caption and the app mark.
 */
@Composable
fun ShareCard(icon: ImageVector, tint: Color, title: String, subtitle: String, caption: String?) {
    Box(
        Modifier
            .requiredSize(360.dp)
            .background(Brush.linearGradient(listOf(lerp(tint, Color.Black, 0.35f), lerp(tint, Color.Black, 0.8f)))),
        contentAlignment = Alignment.Center,
    ) {
        Box(Modifier.size(300.dp).offset(120.dp, (-130).dp).background(Color.White.copy(alpha = 0.08f), CircleShape))
        Column(Modifier.padding(30.dp), horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(14.dp)) {
            Box(
                Modifier
                    .size(112.dp)
                    .background(tint.copy(alpha = 0.55f), CircleShape)
                    .border(1.5.dp, Color.White.copy(alpha = 0.5f), CircleShape),
                contentAlignment = Alignment.Center,
            ) { Icon(icon, contentDescription = null, tint = Color.White, modifier = Modifier.size(54.dp)) }
            Text(title, color = Color.White, fontSize = 30.sp, fontWeight = FontWeight.Bold, textAlign = TextAlign.Center,
                maxLines = 2, lineHeight = 34.sp)
            Text(subtitle, color = Color.White.copy(alpha = 0.85f), fontSize = 17.sp, textAlign = TextAlign.Center,
                maxLines = 3, lineHeight = 22.sp)
            if (caption != null) {
                Text(caption, color = Color.White.copy(alpha = 0.7f), fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
            }
            Spacer(Modifier.height(6.dp))
            // App mark: the same Latin cross as on the title screen and the home screen
            Row(Modifier.alpha(0.85f), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(7.dp)) {
                Canvas(Modifier.size(12.dp, 21.dp)) {
                    val t = size.width * 0.2f
                    val brush = Brush.verticalGradient(listOf(Color.White, Color.White.copy(alpha = 0.82f)))
                    val corner = CornerRadius(t * 0.2f)
                    drawRoundRect(brush, Offset(size.width / 2 - t / 2, 0f), Size(t, size.height), corner)
                    drawRoundRect(brush, Offset(0f, size.height * 0.3f - t / 2), Size(size.width, t), corner)
                }
                Text("Pray", color = Color.White, fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
            }
        }
    }
}

/**
 * Draws the card out of sight into a layer that can be saved as an image when sharing.
 * Nothing of it is visible – the layer is recorded, never drawn on the screen.
 */
@Composable
fun rememberShareCardLayer(content: @Composable () -> Unit): GraphicsLayer {
    val layer = rememberGraphicsLayer()
    Box(Modifier.size(1.dp).clipToBounds()) {
        // Its own full size, so the recording is not cut to the hidden box around it
        Box(Modifier.requiredSize(360.dp).drawWithContent { layer.record { this@drawWithContent.drawContent() } }) { content() }
    }
    return layer
}

/** Saves the card and opens the system share sheet with the image and the text */
suspend fun shareCard(context: Context, layer: GraphicsLayer, text: String) {
    val bitmap = runCatching { layer.toImageBitmap().asAndroidBitmap() }.getOrNull() ?: return share(context, text)
    val dir = File(context.cacheDir, "share").apply { mkdirs() }
    val file = File(dir, "pray.png")
    file.outputStream().use { bitmap.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }
    val uri = FileProvider.getUriForFile(context, "${context.packageName}.share", file)
    val intent = Intent(Intent.ACTION_SEND).apply {
        type = "image/png"
        putExtra(Intent.EXTRA_STREAM, uri)
        putExtra(Intent.EXTRA_TEXT, text)
        // The preview in the share sheet
        clipData = ClipData.newRawUri(null, uri)
        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
    }
    context.startActivity(Intent.createChooser(intent, null))
}
