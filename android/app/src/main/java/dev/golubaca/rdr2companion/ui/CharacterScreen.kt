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
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Bolt
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.Visibility
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import dev.golubaca.rdr2companion.AppContainer
import dev.golubaca.rdr2companion.data.Fmt
import dev.golubaca.rdr2companion.data.Ped
import dev.golubaca.rdr2companion.data.Status
import dev.golubaca.rdr2companion.data.WorldState

@Composable
fun CharacterScreen(container: AppContainer) {
    val game = container.game
    val state by game.state.collectAsStateWithLifecycle()
    val status by game.status.collectAsStateWithLifecycle()
    val trail by game.trail.collectAsStateWithLifecycle()
    val trailDistance by game.trailDistanceMeters.collectAsStateWithLifecycle()
    val player = state?.player
    var showSettings by remember { mutableStateOf(false) }

    ScreenBackdrop(glow = Rd.Red) {
        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = androidx.compose.foundation.layout.PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            item {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Row(verticalAlignment = Alignment.Top) {
                        PlayerSeal(player?.dead == true)
                        Spacer(Modifier.size(13.dp))
                        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(7.dp)) {
                                Text(
                                    text = game.nearestSettlement()?.let { "NEAR ${it.uppercase()}" } ?: "THE FRONTIER",
                                    style = MaterialTheme.typography.labelSmall,
                                    color = Rd.Gold,
                                )
                                StatusChip(status)
                            }
                            Text(
                                text = "Arthur Morgan",
                                style = MaterialTheme.typography.displaySmall,
                                color = Rd.Parchment,
                            )
                            Row(horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                                Text(badgeLine(state, status), style = MaterialTheme.typography.labelSmall, color = Rd.Dim)
                                state?.stat("HONOR_CURRENT")?.let { honor ->
                                    Text("·", color = Rd.Dim.copy(alpha = 0.5f))
                                    Text(
                                        "HONOR ${Fmt.honor(honor)}",
                                        style = MaterialTheme.typography.labelSmall,
                                        color = if (honor >= 0) Rd.Gold else Rd.Red,
                                    )
                                }
                            }
                        }
                        IconButton(onClick = { showSettings = true }) {
                            Icon(Icons.Filled.Settings, contentDescription = "Settings", tint = Rd.Parchment)
                        }
                    }
                    GoldRule()
                }
            }

            if (status != Status.LIVE) {
                item {
                    Row(
                        modifier = Modifier
                            .clip(RoundedCornerShape(12.dp))
                            .background(Rd.Leather.copy(alpha = 0.56f))
                            .padding(horizontal = 12.dp, vertical = 9.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        Text(status.label, style = MaterialTheme.typography.labelSmall, color = Rd.Gold)
                        Text(
                            text = game.statusDetail(),
                            style = MaterialTheme.typography.bodySmall,
                            color = Rd.Dim,
                        )
                    }
                }
            }

            item {
                DetailCard(title = "Condition") {
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        CoreDial("Health", Icons.Filled.Favorite, player?.health, player?.healthMax, player?.healthCore, Rd.Red, 98.dp)
                        CoreDial("Stamina", Icons.Filled.Bolt, player?.stamina, player?.staminaMax, player?.staminaCore, Rd.Green, 98.dp)
                        CoreDial("Dead Eye", Icons.Filled.Visibility, player?.deadEye, player?.deadEyeMax, player?.deadEyeCore, Rd.Gold, 98.dp)
                    }
                }
            }

            item {
                DetailCard(title = "Horse", trailing = if (state?.horse?.riding == true) "Riding" else null) {
                    val horse = state?.horse
                    if (horse == null) {
                        Text("No horse nearby.", style = MaterialTheme.typography.bodyMedium, color = Rd.Dim)
                    } else {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            InfoTile(
                                label = "Condition",
                                value = "${horse.health.toInt()} / ${horse.healthMax.toInt()}",
                                detail = "Health",
                                tint = Rd.Copper,
                                modifier = Modifier.weight(1f),
                            )
                            Spacer(Modifier.size(8.dp))
                            InfoTile(
                                label = "Stamina",
                                value = "${horse.stamina.toInt()} / ${horse.staminaMax.toInt()}",
                                detail = "Horse",
                                tint = Rd.Copper,
                                modifier = Modifier.weight(1f),
                            )
                        }
                        val playerPoint = player?.point
                        if (playerPoint != null) {
                            val distance = playerPoint.distanceTo(horse.point)
                            Text(
                                text = if (distance < 5) "Your horse is with you." else "Horse is ${Fmt.distance(distance)} away.",
                                style = MaterialTheme.typography.bodySmall,
                                color = Rd.Dim,
                            )
                        }
                    }
                }
            }

            item {
                DetailCard(title = "World") {
                    val clock = state?.time
                    val weather = state?.weather
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        InfoTile("Cash", Fmt.cash(state?.cash), "Balance", Rd.Gold, Modifier.weight(1f))
                        InfoTile("Bounty", Fmt.cash(player?.bounty), if (state?.wanted == true) "Wanted" else "Clean", if (state?.wanted == true) Rd.Red else Rd.Parchment, Modifier.weight(1f))
                    }
                    Spacer(Modifier.height(8.dp))
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        InfoTile("Clock", clock?.let { Fmt.clock(it.hour, it.minute) } ?: "—", clock?.let { Fmt.gameDate(it) } ?: "Game time", Rd.Parchment, Modifier.weight(1f))
                        InfoTile("Weather", weather?.let { Fmt.weather(it.current) } ?: "—", weather?.next?.let { "Next: ${Fmt.weather(it)}" }, Rd.Parchment, Modifier.weight(1f))
                    }
                    if (state?.onMission == true) {
                        Spacer(Modifier.height(8.dp))
                        Pill("ON A MISSION", Rd.Gold)
                    }
                }
            }

            item {
                DetailCard(title = "Position") {
                    val point = player?.point
                    Text(
                        text = point?.let { Fmt.position(it) } ?: "Waiting for the game",
                        style = MaterialTheme.typography.titleMedium,
                        color = Rd.Parchment,
                    )
                    Text(
                        text = game.nearestSettlement()?.let { "Nearest settlement: $it" } ?: "The frontier",
                        style = MaterialTheme.typography.bodySmall,
                        color = Rd.Dim,
                    )
                }
            }

            item {
                DetailCard(title = "Trail", trailing = "On device") {
                    Text(
                        text = "${trail.sumOf { it.size }} points · ${Fmt.distance(trailDistance)} travelled",
                        style = MaterialTheme.typography.bodyMedium,
                        color = Rd.ParchmentDim,
                    )
                    Text(
                        text = "The gold line follows your ride. It is kept locally and is not sent to the game.",
                        style = MaterialTheme.typography.bodySmall,
                        color = Rd.Dim,
                    )
                    androidx.compose.material3.TextButton(onClick = { game.clearTrail() }) {
                        Text("Clear trail", color = Rd.Gold)
                    }
                }
            }
        }
    }

    if (showSettings) {
        SettingsSheet(container) { showSettings = false }
    }
}

private fun badgeLine(state: WorldState?, status: Status): String {
    if (state?.player?.dead == true) return "DEAD"
    if (state?.wanted == true) return "WANTED"
    if (state?.onMission == true) return "ON A MISSION"
    if (state?.horse?.riding == true) return "IN THE SADDLE"
    if (status == Status.LIVE) return "FREE ROAM"
    return "WAITING FOR THE GAME"
}

@Composable
private fun PlayerSeal(dead: Boolean) {
    Box(
        Modifier
            .size(48.dp)
            .clip(CircleShape)
            .background(if (dead) Rd.Red.copy(alpha = 0.25f) else Rd.Leather),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            text = if (dead) "X" else "AM",
            style = MaterialTheme.typography.titleMedium,
            color = if (dead) Rd.Red else Rd.Gold,
        )
    }
}

@Composable
fun CoreDial(
    title: String,
    symbol: ImageVector,
    value: Double?,
    maxValue: Double?,
    core: Double?,
    tint: Color,
    size: Dp,
) {
    val fraction = if (value != null && maxValue != null && maxValue > 0) {
        Fmt.percent(value, maxValue)
    } else 0.0
    val coreFraction = ((core ?: 0.0) / 100.0).coerceIn(0.0, 1.0)

    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(3.dp)) {
        Box(Modifier.size(size), contentAlignment = Alignment.Center) {
            Canvas(Modifier.fillMaxSize()) {
                val stroke = 5.dp.toPx()
                val inset = stroke / 2 + 2.dp.toPx()
                val arcSize = Size(this.size.width - inset * 2, this.size.height - inset * 2)
                val topLeft = Offset(inset, inset)
                drawArc(
                    color = Rd.Parchment.copy(alpha = 0.07f),
                    startAngle = -90f,
                    sweepAngle = 360f,
                    useCenter = false,
                    topLeft = topLeft,
                    size = arcSize,
                    style = Stroke(stroke, cap = StrokeCap.Round),
                )
                drawArc(
                    color = tint,
                    startAngle = -90f,
                    sweepAngle = (360 * fraction).toFloat(),
                    useCenter = false,
                    topLeft = topLeft,
                    size = arcSize,
                    style = Stroke(stroke, cap = StrokeCap.Round),
                )
                val coreInset = inset + 9.dp.toPx()
                drawArc(
                    color = tint.copy(alpha = 0.45f),
                    startAngle = -90f,
                    sweepAngle = (360 * coreFraction).toFloat(),
                    useCenter = false,
                    topLeft = Offset(coreInset, coreInset),
                    size = Size(this.size.width - coreInset * 2, this.size.height - coreInset * 2),
                    style = Stroke(2.dp.toPx(), cap = StrokeCap.Round),
                )
            }
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Icon(symbol, contentDescription = title, tint = tint, modifier = Modifier.size(15.dp))
                Text(
                    text = if (value != null) value.toInt().toString() else "—",
                    style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold),
                    color = Rd.Parchment,
                )
                Text(title.uppercase(), style = MaterialTheme.typography.labelSmall, color = Rd.Dim)
            }
        }
    }
}
