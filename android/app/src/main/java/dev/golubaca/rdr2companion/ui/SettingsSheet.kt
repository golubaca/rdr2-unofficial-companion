@file:OptIn(androidx.compose.material3.ExperimentalMaterial3Api::class)

package dev.golubaca.rdr2companion.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TextFieldDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import dev.golubaca.rdr2companion.AppContainer
import kotlinx.coroutines.launch

@Composable
fun SettingsSheet(container: AppContainer, onDismiss: () -> Unit) {
    val game = container.game
    val status by game.status.collectAsStateWithLifecycle()
    val host by game.host.collectAsStateWithLifecycle()
    val autoConnect by game.autoConnect.collectAsStateWithLifecycle()
    val showTrail by game.showTrail.collectAsStateWithLifecycle()
    val haptics by game.haptics.collectAsStateWithLifecycle()
    val keepAwake by game.keepAwake.collectAsStateWithLifecycle()
    val recentHosts by game.recentHosts.collectAsStateWithLifecycle()
    val log by game.connectionLog.collectAsStateWithLifecycle()
    var hostField by remember(host) { mutableStateOf(host) }
    var cacheBytes by remember { mutableStateOf<Long?>(null) }
    val scope = rememberCoroutineScope()

    LaunchedEffect(Unit) { cacheBytes = container.tiles.cacheSize() }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        containerColor = Rd.Ink,
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 18.dp, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text("CONNECTION & SETTINGS", style = MaterialTheme.typography.labelMedium, color = Rd.Gold)
                    Text("Campfire", style = MaterialTheme.typography.displaySmall, color = Rd.Parchment)
                }
                IconButton(onClick = onDismiss) {
                    Icon(Icons.Filled.Close, contentDescription = "Close", tint = Rd.Dim)
                }
            }
            GoldRule()

            DetailCard(title = "Connection", trailing = status.label) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    StatusChip(status)
                    Text(
                        text = game.statusDetail(),
                        style = MaterialTheme.typography.bodySmall,
                        color = Rd.Dim,
                        maxLines = 2,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
                OutlinedTextField(
                    value = hostField,
                    onValueChange = { hostField = it },
                    modifier = Modifier.fillMaxWidth(),
                    singleLine = true,
                    label = { Text("Gaming PC address", color = Rd.Dim) },
                    suffix = { Text(":${dev.golubaca.rdr2companion.data.GameRepository.PORT}", color = Rd.Dim) },
                    colors = TextFieldDefaults.colors(
                        focusedContainerColor = Rd.Ink.copy(alpha = 0.5f),
                        unfocusedContainerColor = Rd.Ink.copy(alpha = 0.5f),
                        focusedTextColor = Rd.Parchment,
                        unfocusedTextColor = Rd.Parchment,
                        focusedIndicatorColor = Rd.Gold.copy(alpha = 0.45f),
                        unfocusedIndicatorColor = Rd.Parchment.copy(alpha = 0.08f),
                    ),
                    shape = RoundedCornerShape(12.dp),
                )
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Button(
                        onClick = { game.connect(hostField) },
                        colors = ButtonDefaults.buttonColors(containerColor = Rd.Gold, contentColor = Rd.Ink),
                        shape = RoundedCornerShape(10.dp),
                    ) { Text("Connect") }
                    TextButton(onClick = { game.disconnect() }) { Text("Disconnect", color = Rd.Dim) }
                }
                if (recentHosts.isNotEmpty()) {
                    Text(
                        text = "Recent: ${recentHosts.joinToString(" · ")}",
                        style = MaterialTheme.typography.bodySmall,
                        color = Rd.Dim,
                    )
                }
            }

            DetailCard(title = "Map") {
                ToggleRow("Show trail", showTrail) { game.setShowTrail(it) }
                ToggleRow("Keep screen awake", keepAwake) { game.setKeepAwake(it) }
                ToggleRow("Haptics", haptics) { game.setHaptics(it) }
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text("Map tile cache", style = MaterialTheme.typography.bodyMedium, color = Rd.ParchmentDim)
                        Text(
                            text = cacheBytes?.let { "%.1f MB".format(it / 1_048_576.0) } ?: "Calculating…",
                            style = MaterialTheme.typography.labelSmall,
                            color = Rd.Dim,
                        )
                    }
                    TextButton(onClick = {
                        scope.launch {
                            container.tiles.clear()
                            cacheBytes = container.tiles.cacheSize()
                        }
                    }) { Text("Clear", color = Rd.Gold) }
                }
                TextButton(onClick = { game.clearTrail() }) { Text("Clear trail", color = Rd.Gold) }
            }

            DetailCard(title = "Preferences") {
                ToggleRow("Auto-connect", autoConnect) { game.setAutoConnect(it) }
                Text(
                    text = "The app reconnects automatically after a lost link. The socket is killed when Android suspends the app, so it reconnects when you return.",
                    style = MaterialTheme.typography.bodySmall,
                    color = Rd.Dim,
                )
            }

            DetailCard(title = "Connection log") {
                if (log.isEmpty()) {
                    Text("No events yet.", style = MaterialTheme.typography.bodySmall, color = Rd.Dim)
                } else {
                    for (line in log.takeLast(10)) {
                        Text(line, style = MaterialTheme.typography.bodySmall, color = Rd.Dim)
                    }
                }
            }

            DetailCard(title = "About") {
                val pluginVersion by game.pluginVersion.collectAsStateWithLifecycle()
                Text("RDR2 Companion ${dev.golubaca.rdr2companion.BuildConfig.VERSION_NAME}", style = MaterialTheme.typography.bodyMedium, color = Rd.Parchment)
                Text("Plugin ${pluginVersion ?: "not connected yet"}", style = MaterialTheme.typography.bodySmall, color = Rd.Dim)
                Text(
                    "Unofficial fan project. Map and compendium imagery © Rockstar Games. Field guide data from openly licensed community sources.",
                    style = MaterialTheme.typography.bodySmall,
                    color = Rd.Dim,
                )
            }

            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                TextButton(onClick = {
                    game.forgetHost()
                    onDismiss()
                }) {
                    Text("Forget this PC", color = Rd.Red)
                }
                Spacer(Modifier.weight(1f))
                TextButton(onClick = onDismiss) { Text("Done", color = Rd.Gold) }
            }
            Spacer(Modifier.height(16.dp))
        }
    }
}

@Composable
private fun ToggleRow(label: String, checked: Boolean, onCheckedChange: (Boolean) -> Unit) {
    Row(
        modifier = Modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(label, style = MaterialTheme.typography.bodyMedium, color = Rd.ParchmentDim, modifier = Modifier.weight(1f))
        Switch(
            checked = checked,
            onCheckedChange = onCheckedChange,
            colors = SwitchDefaults.colors(
                checkedThumbColor = Rd.Ink,
                checkedTrackColor = Rd.Gold,
                uncheckedThumbColor = Rd.Dim,
                uncheckedTrackColor = Rd.Leather,
            ),
        )
    }
}
