package dev.golubaca.rdr2companion.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import dev.golubaca.rdr2companion.AppContainer
import dev.golubaca.rdr2companion.data.Catalogue
import dev.golubaca.rdr2companion.data.Fmt
import dev.golubaca.rdr2companion.data.StatFormat

@Composable
fun JournalScreen(container: AppContainer) {
    val game = container.game
    val state by game.state.collectAsStateWithLifecycle()
    val status by game.status.collectAsStateWithLifecycle()
    val groups = Catalogue.stats.map { it.group }.distinct()

    ScreenBackdrop(glow = Rd.Gold) {
        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = androidx.compose.foundation.layout.PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            item {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Row(verticalAlignment = Alignment.Top) {
                        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                            Text("FIELD NOTES", style = MaterialTheme.typography.labelMedium, color = Rd.Gold)
                            Text("The Journal", style = MaterialTheme.typography.displaySmall, color = Rd.Parchment)
                            Text(
                                text = state?.time?.let { "${Fmt.gameDate(it)} · ${Fmt.clock(it.hour, it.minute)}" }
                                    ?: "Waiting for the game",
                                style = MaterialTheme.typography.bodySmall,
                                color = Rd.Dim,
                            )
                        }
                        StatusChip(status)
                    }
                    Text(
                        text = "“The land keeps a tally of every mile, every shot, and every name.”",
                        style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Normal),
                        color = Rd.ParchmentDim.copy(alpha = 0.85f),
                    )
                    GoldRule()
                }
            }

            item {
                DetailCard(
                    title = "Challenges",
                    trailing = if (game.challengeMaxTotal() > 0) "${game.challengeTotal()} / ${game.challengeMaxTotal()} ranks" else null,
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        ProgressRing(
                            fraction = if (game.challengeMaxTotal() > 0) {
                                game.challengeTotal().toDouble() / game.challengeMaxTotal()
                            } else 0.0,
                            modifier = Modifier.size(72.dp),
                        )
                        Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
                            Text("Nine trades, ninety ranks", style = MaterialTheme.typography.titleMedium, color = Rd.Parchment)
                            Text(
                                "Every completed rank is tracked straight from the game.",
                                style = MaterialTheme.typography.bodySmall,
                                color = Rd.Dim,
                            )
                        }
                    }
                    Column(verticalArrangement = Arrangement.spacedBy(7.dp)) {
                        for (challenge in Catalogue.challenges) {
                            val value = state?.challenges?.get(challenge.key)
                            ChallengeBar(
                                name = challenge.name,
                                rank = value?.rank ?: 0,
                                maxRank = value?.max ?: 10,
                            )
                        }
                    }
                }
            }

            for (group in groups) {
                item {
                    DetailCard(
                        title = group,
                        trailing = if (group == "Money & honor") "Lifetime" else null,
                    ) {
                        for (spec in Catalogue.stats.filter { it.group == group }) {
                            val raw = game.value(spec)
                            LedgerRow(
                                label = spec.label,
                                value = if (raw == null) "—" else spec.format.format(raw),
                                tint = if (raw == null) Rd.Dim else Rd.Parchment,
                            )
                        }
                    }
                }
            }

            item {
                Text(
                    text = "Stats are read only for the keys this client watches. The game returns raw values; the journal applies the display format.",
                    style = MaterialTheme.typography.bodySmall,
                    color = Rd.Dim.copy(alpha = 0.8f),
                    modifier = Modifier.padding(horizontal = 4.dp),
                )
            }
        }
    }
}

@Composable
private fun ChallengeBar(name: String, rank: Int, maxRank: Int) {
    Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(name, style = MaterialTheme.typography.bodySmall, color = Rd.ParchmentDim, modifier = Modifier.weight(1f))
            Text("$rank / $maxRank", style = MaterialTheme.typography.labelSmall, color = Rd.Gold)
        }
        ProgressBar(
            fraction = if (maxRank > 0) rank.toDouble() / maxRank else 0.0,
            color = if (rank >= maxRank) Rd.Green else Rd.Gold,
            height = 5,
        )
    }
}

@Composable
fun ProgressRing(fraction: Double, modifier: Modifier = Modifier, color: Color = Rd.Gold) {
    androidx.compose.foundation.Canvas(modifier) {
        val stroke = 5.dp.toPx()
        val inset = stroke / 2
        drawArc(
            color = Rd.Parchment.copy(alpha = 0.07f),
            startAngle = -90f,
            sweepAngle = 360f,
            useCenter = false,
            topLeft = androidx.compose.ui.geometry.Offset(inset, inset),
            size = androidx.compose.ui.geometry.Size(size.width - inset * 2, size.height - inset * 2),
            style = androidx.compose.ui.graphics.drawscope.Stroke(stroke, cap = androidx.compose.ui.graphics.StrokeCap.Round),
        )
        drawArc(
            color = color,
            startAngle = -90f,
            sweepAngle = (360 * fraction.coerceIn(0.0, 1.0)).toFloat(),
            useCenter = false,
            topLeft = androidx.compose.ui.geometry.Offset(inset, inset),
            size = androidx.compose.ui.geometry.Size(size.width - inset * 2, size.height - inset * 2),
            style = androidx.compose.ui.graphics.drawscope.Stroke(stroke, cap = androidx.compose.ui.graphics.StrokeCap.Round),
        )
    }
}
