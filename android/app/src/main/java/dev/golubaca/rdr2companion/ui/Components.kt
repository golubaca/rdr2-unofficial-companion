package dev.golubaca.rdr2companion.ui

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Pets
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import dev.golubaca.rdr2companion.data.Status
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.net.URL

@Composable
fun ScreenBackdrop(
    glow: Color = Rd.Gold,
    content: @Composable () -> Unit,
) {
    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Rd.InkDeep),
    ) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(
                    Brush.verticalGradient(
                        0f to glow.copy(alpha = 0.10f),
                        0.35f to Rd.Ink.copy(alpha = 0f),
                        1f to Rd.InkDeep,
                    ),
                ),
        )
        content()
    }
}

@Composable
fun GoldRule(modifier: Modifier = Modifier, width: Float? = null) {
    Row(
        modifier = modifier
            .then(if (width != null) Modifier.width(width.dp) else Modifier.fillMaxWidth()),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Box(
            Modifier
                .weight(1f)
                .height(1.dp)
                .background(Brush.horizontalGradient(listOf(Color.Transparent, Rd.Gold.copy(alpha = 0.45f)))),
        )
        Box(
            Modifier
                .size(5.dp)
                .background(Rd.Gold.copy(alpha = 0.65f), RoundedCornerShape(1.dp)),
        )
        Box(
            Modifier
                .weight(1f)
                .height(1.dp)
                .background(Brush.horizontalGradient(listOf(Rd.Gold.copy(alpha = 0.45f), Color.Transparent))),
        )
    }
}

@Composable
fun ScreenHeader(
    eyebrow: String,
    title: String,
    subtitle: String? = null,
    trailing: @Composable (() -> Unit)? = null,
) {
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Row(verticalAlignment = Alignment.Top) {
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(
                    text = eyebrow.uppercase(),
                    style = MaterialTheme.typography.labelMedium,
                    color = Rd.Gold,
                )
                Text(
                    text = title,
                    style = MaterialTheme.typography.displaySmall,
                    color = Rd.Parchment,
                )
                if (subtitle != null) {
                    Text(
                        text = subtitle,
                        style = MaterialTheme.typography.bodySmall,
                        color = Rd.Dim,
                    )
                }
            }
            trailing?.invoke()
        }
        GoldRule()
    }
}

@Composable
fun StatusChip(status: Status) {
    val color = when (status) {
        Status.LIVE -> Rd.Green
        Status.CONNECTING, Status.WAITING, Status.PAUSED -> Rd.Gold
        Status.LOST -> Rd.Red
        Status.IDLE -> Rd.Dim
    }
    Row(
        modifier = Modifier
            .clip(CircleShape)
            .background(Rd.Leather)
            .border(1.dp, color.copy(alpha = 0.28f), CircleShape)
            .padding(horizontal = 9.dp, vertical = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Box(
            Modifier
                .size(6.dp)
                .background(color, CircleShape),
        )
        Text(
            text = status.label,
            style = MaterialTheme.typography.labelSmall,
            color = Rd.ParchmentDim,
        )
    }
}

@Composable
fun DetailCard(
    title: String,
    trailing: String? = null,
    content: @Composable () -> Unit,
) {
    Surface(
        modifier = Modifier.fillMaxWidth(),
        color = Rd.Leather.copy(alpha = 0.66f),
        shape = Rd.CardShape,
        border = androidx.compose.foundation.BorderStroke(1.dp, Rd.Parchment.copy(alpha = 0.06f)),
    ) {
        Column(
            modifier = Modifier.padding(14.dp),
            verticalArrangement = Arrangement.spacedBy(11.dp),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(
                    text = title.uppercase(),
                    style = MaterialTheme.typography.labelMedium,
                    color = Rd.Dim,
                )
                Spacer(Modifier.weight(1f))
                if (trailing != null) {
                    Text(
                        text = trailing,
                        style = MaterialTheme.typography.labelSmall,
                        color = Rd.Gold,
                    )
                }
            }
            content()
        }
    }
}

@Composable
fun InfoTile(
    label: String,
    value: String,
    detail: String? = null,
    tint: Color = Rd.Parchment,
    modifier: Modifier = Modifier,
) {
    Column(
        modifier = modifier
            .clip(Rd.SmallShape)
            .background(Rd.Leather.copy(alpha = 0.58f))
            .border(1.dp, Rd.Parchment.copy(alpha = 0.06f), Rd.SmallShape)
            .padding(11.dp),
        verticalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        Text(
            text = label.uppercase(),
            style = MaterialTheme.typography.labelSmall,
            color = Rd.Dim,
        )
        Text(
            text = value,
            style = MaterialTheme.typography.titleMedium.copy(fontSize = 17.sp),
            color = tint,
            maxLines = 1,
        )
        if (detail != null) {
            Text(
                text = detail,
                style = MaterialTheme.typography.bodySmall,
                color = Rd.Dim,
                maxLines = 1,
            )
        }
    }
}

@Composable
fun SectionLabel(text: String, accent: Color = Rd.Dim) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        Text(
            text = text.uppercase(),
            style = MaterialTheme.typography.labelMedium,
            color = accent,
        )
        Box(
            Modifier
                .weight(1f)
                .height(1.dp)
                .background(Rd.Gold.copy(alpha = 0.14f)),
        )
    }
}

@Composable
fun ProgressBar(
    fraction: Double,
    modifier: Modifier = Modifier,
    color: Color = Rd.Gold,
    height: Int = 6,
) {
    Box(
        modifier = modifier
            .height(height.dp)
            .clip(CircleShape)
            .background(Rd.Parchment.copy(alpha = 0.07f)),
    ) {
        Box(
            Modifier
                .fillMaxWidth(fraction.coerceIn(0.0, 1.0).toFloat())
                .height(height.dp)
                .background(color, CircleShape),
        )
    }
}

@Composable
fun LedgerRow(label: String, value: String, tint: Color = Rd.Parchment) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(vertical = 5.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            text = label,
            style = MaterialTheme.typography.bodyMedium,
            color = Rd.ParchmentDim,
            modifier = Modifier.weight(1f),
        )
        Text(
            text = value,
            style = MaterialTheme.typography.bodyMedium.copy(fontWeight = FontWeight.SemiBold),
            color = tint,
        )
    }
}

@Composable
fun Pill(text: String, tint: Color = Rd.Gold, fill: Color = tint.copy(alpha = 0.12f)) {
    Text(
        text = text,
        style = MaterialTheme.typography.labelSmall,
        color = tint,
        modifier = Modifier
            .clip(CircleShape)
            .background(fill)
            .padding(horizontal = 7.dp, vertical = 3.dp),
    )
}

private val imageCache = mutableMapOf<String, Bitmap>()

@Composable
fun RemoteImage(
    url: String?,
    modifier: Modifier = Modifier,
    contentDescription: String? = null,
    fallback: @Composable () -> Unit = {
        Icon(
            imageVector = Icons.Filled.Pets,
            contentDescription = contentDescription,
            tint = Rd.Gold.copy(alpha = 0.5f),
            modifier = Modifier.size(44.dp),
        )
    },
) {
    var bitmap by remember(url) { mutableStateOf(url?.let { imageCache[it] }) }
    var loading by remember(url) { mutableStateOf(bitmap == null && url != null) }

    LaunchedEffect(url) {
        if (url == null || bitmap != null) return@LaunchedEffect
        loading = true
        val loaded = withContext(Dispatchers.IO) {
            runCatching {
                URL(url).openStream().use { BitmapFactory.decodeStream(it) }
            }.getOrNull()
        }
        if (loaded != null) imageCache[url] = loaded
        bitmap = loaded
        loading = false
    }

    Box(
        modifier = modifier
            .clip(Rd.SmallShape)
            .background(Brush.verticalGradient(listOf(Color(0xFF383025), Rd.Ink))),
        contentAlignment = Alignment.Center,
    ) {
        when {
            bitmap != null -> Image(
                bitmap = bitmap!!.asImageBitmap(),
                contentDescription = contentDescription,
                contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize(),
            )
            loading -> CircularProgressIndicator(color = Rd.Gold, strokeWidth = 2.dp, modifier = Modifier.size(24.dp))
            else -> fallback()
        }
    }
}
