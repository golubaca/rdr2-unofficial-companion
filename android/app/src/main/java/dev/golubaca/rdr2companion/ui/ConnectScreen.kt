package dev.golubaca.rdr2companion.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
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
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.NetworkCheck
import androidx.compose.material.icons.filled.NetworkLocked
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextFieldDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.FocusManager
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import dev.golubaca.rdr2companion.AppContainer
import dev.golubaca.rdr2companion.data.Status
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin

@Composable
fun ConnectScreen(container: AppContainer) {
    val game = container.game
    val savedHost by game.host.collectAsStateWithLifecycle()
    val status by game.status.collectAsStateWithLifecycle()
    val recentHosts by game.recentHosts.collectAsStateWithLifecycle()
    val focus = LocalFocusManager.current
    var host by remember(savedHost) { mutableStateOf(savedHost) }
    var detail by remember { mutableStateOf("Start Story Mode on the PC, then connect.") }

    LaunchedEffect(Unit) {
        if (game.hasConnected.value) game.appBecameActive()
    }

    ScreenBackdrop(glow = Rd.Gold) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 22.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Spacer(Modifier.height(56.dp))
            CompassEmblem(132.dp)
            Spacer(Modifier.height(18.dp))
            Text(
                text = "RED DEAD",
                style = MaterialTheme.typography.displayLarge.copy(fontSize = 38.sp, letterSpacing = 7.sp),
                color = Rd.Gold,
                textAlign = TextAlign.Center,
            )
            Text(
                text = "COMPANION",
                style = MaterialTheme.typography.labelMedium.copy(letterSpacing = 9.sp),
                color = Rd.Parchment.copy(alpha = 0.82f),
            )
            Spacer(Modifier.height(12.dp))
            GoldRule(width = 160f)
            Spacer(Modifier.height(10.dp))
            Text(
                text = "YOUR FRONTIER, IN YOUR POCKET",
                style = MaterialTheme.typography.labelSmall.copy(letterSpacing = 2.sp),
                color = Rd.Dim,
                textAlign = TextAlign.Center,
            )
            Spacer(Modifier.height(30.dp))

            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(Rd.CardShape)
                    .background(Rd.Leather.copy(alpha = 0.72f))
                    .padding(16.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text("GAMING PC", style = MaterialTheme.typography.labelMedium, color = Rd.Dim)
                    Spacer(Modifier.weight(1f))
                    StatusChip(status)
                }
                OutlinedTextField(
                    value = host,
                    onValueChange = { host = it },
                    modifier = Modifier.fillMaxWidth(),
                    singleLine = true,
                    placeholder = { Text("192.168.1.20", color = Rd.Dim.copy(alpha = 0.6f)) },
                    leadingIcon = {
                        Icon(
                            imageVector = if (host.isBlank()) Icons.Filled.NetworkLocked else Icons.Filled.NetworkCheck,
                            contentDescription = null,
                            tint = Rd.Gold.copy(alpha = 0.8f),
                        )
                    },
                    suffix = { Text(":${dev.golubaca.rdr2companion.data.GameRepository.PORT}", color = Rd.Dim.copy(alpha = 0.7f)) },
                    keyboardOptions = KeyboardOptions(
                        keyboardType = KeyboardType.Uri,
                        imeAction = ImeAction.Go,
                    ),
                    keyboardActions = KeyboardActions(onGo = {
                        focus.clearFocus()
                        game.connect(host)
                    }),
                    colors = TextFieldDefaults.colors(
                        focusedContainerColor = Rd.Ink.copy(alpha = 0.55f),
                        unfocusedContainerColor = Rd.Ink.copy(alpha = 0.55f),
                        focusedTextColor = Rd.Parchment,
                        unfocusedTextColor = Rd.Parchment,
                        cursorColor = Rd.Gold,
                        focusedIndicatorColor = Rd.Gold.copy(alpha = 0.45f),
                        unfocusedIndicatorColor = Rd.Parchment.copy(alpha = 0.08f),
                    ),
                    shape = RoundedCornerShape(12.dp),
                )
                Button(
                    onClick = {
                        focus.clearFocus()
                        game.connect(host)
                        detail = "Connecting…"
                    },
                    modifier = Modifier.fillMaxWidth(),
                    colors = ButtonDefaults.buttonColors(containerColor = Rd.Gold, contentColor = Rd.Ink),
                    shape = RoundedCornerShape(12.dp),
                ) {
                    Text(
                        text = "CONNECT",
                        style = MaterialTheme.typography.labelLarge.copy(letterSpacing = 1.5.sp),
                    )
                }
                Text(
                    text = if (status == Status.LOST) game.statusDetail() else detail,
                    style = MaterialTheme.typography.bodySmall,
                    color = if (status == Status.LOST) Rd.Red else Rd.Dim,
                )
            }

            if (recentHosts.isNotEmpty()) {
                Spacer(Modifier.height(16.dp))
                Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Text("RECENT PCS", style = MaterialTheme.typography.labelSmall, color = Rd.Dim)
                    recentHosts.forEach { recent ->
                        Text(
                            text = recent,
                            style = MaterialTheme.typography.bodySmall,
                            color = Rd.Gold,
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(8.dp))
                                .background(Rd.Leather.copy(alpha = 0.5f))
                                .padding(horizontal = 10.dp, vertical = 8.dp),
                        )
                    }
                }
            }

            Spacer(Modifier.height(22.dp))
            Text(
                text = "Start Red Dead Redemption 2 in Story Mode first. The plugin only listens while the game script runs. Keep the phone and PC on the same Wi-Fi or Tailscale network.",
                style = MaterialTheme.typography.bodySmall,
                color = Rd.Dim,
                textAlign = TextAlign.Center,
            )
            Spacer(Modifier.height(24.dp))
            Text(
                text = "Unofficial fan project. Map © Rockstar Games.",
                style = MaterialTheme.typography.labelSmall,
                color = Rd.Dim.copy(alpha = 0.55f),
                textAlign = TextAlign.Center,
            )
            Spacer(Modifier.height(28.dp))
        }
    }
}

@Composable
fun CompassEmblem(size: androidx.compose.ui.unit.Dp) {
    Canvas(Modifier.size(size)) {
        val radius = this.size.minDimension / 2
        drawCircle(Rd.Gold.copy(alpha = 0.28f), radius = radius, style = Stroke(1.dp.toPx()))
        drawCircle(Rd.Gold.copy(alpha = 0.14f), radius = radius * 0.82f, style = Stroke(1.dp.toPx()))
        drawCircle(Rd.Gold.copy(alpha = 0.22f), radius = radius * 0.47f, style = Stroke(0.8.dp.toPx()))
        for (index in 0 until 72) {
            val angle = index * 5.0 * PI / 180.0
            val length = if (index % 9 == 0) radius * 0.08f else radius * 0.04f
            val start = radius - 3.dp.toPx()
            drawLine(
                color = Rd.Gold.copy(alpha = if (index % 9 == 0) 0.6f else 0.18f),
                start = center + androidx.compose.ui.geometry.Offset(
                    (cos(angle) * start).toFloat(),
                    (sin(angle) * start).toFloat(),
                ),
                end = center + androidx.compose.ui.geometry.Offset(
                    (cos(angle) * (start - length)).toFloat(),
                    (sin(angle) * (start - length)).toFloat(),
                ),
                strokeWidth = if (index % 9 == 0) 1.2.dp.toPx() else 0.6.dp.toPx(),
            )
        }
        val path = Path()
        val outer = radius * 0.46f
        val inner = radius * 0.17f
        for (index in 0 until 16) {
            val isOuter = index % 2 == 0
            val pointRadius = if (isOuter) outer else inner
            val angle = index / 16.0 * PI * 2 - PI / 2
            val x = center.x + cos(angle).toFloat() * pointRadius
            val y = center.y + sin(angle).toFloat() * pointRadius
            if (index == 0) path.moveTo(x, y) else path.lineTo(x, y)
        }
        path.close()
        drawPath(path, Brush.linearGradient(listOf(Rd.Gold, Rd.Brass)))
        drawCircle(Rd.Ink, radius = radius * 0.075f)
        drawCircle(Rd.Gold, radius = radius * 0.075f, style = Stroke(1.5.dp.toPx()))
    }
}
