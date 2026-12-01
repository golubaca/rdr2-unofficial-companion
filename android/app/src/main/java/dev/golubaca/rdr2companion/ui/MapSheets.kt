@file:OptIn(androidx.compose.material3.ExperimentalMaterial3Api::class)

package dev.golubaca.rdr2companion.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.Checkbox
import androidx.compose.material3.CheckboxDefaults
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TextFieldDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import dev.golubaca.rdr2companion.AppContainer
import dev.golubaca.rdr2companion.data.LiveKind
import dev.golubaca.rdr2companion.data.MapCategory
import dev.golubaca.rdr2companion.data.NearbyItem
import dev.golubaca.rdr2companion.data.POI
import dev.golubaca.rdr2companion.data.WorldPoint
import dev.golubaca.rdr2companion.map.MapSymbols
import dev.golubaca.rdr2companion.map.color as liveColor
import dev.golubaca.rdr2companion.ui.color

@Composable
fun MapLayersSheet(
    container: AppContainer,
    onSpecies: () -> Unit,
    onDismiss: () -> Unit,
) {
    val game = container.game
    val layers by game.layers.collectAsStateWithLifecycle()
    val liveCounts by game.liveCounts.collectAsStateWithLifecycle()
    val groups = game.staticData.categories.map { it.group }.distinct()

    ModalBottomSheet(onDismissRequest = onDismiss, containerColor = Rd.Ink) {
        Column(Modifier.fillMaxWidth().padding(horizontal = 18.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text("MAP LAYERS", style = MaterialTheme.typography.labelMedium, color = Rd.Gold)
                    Text("Layers", style = MaterialTheme.typography.displaySmall, color = Rd.Parchment)
                }
                TextButton(onClick = { game.resetLayers() }) { Text("Reset", color = Rd.Gold) }
            }
            GoldRule()
            LazyColumn(
                modifier = Modifier.height(540.dp),
                contentPadding = androidx.compose.foundation.layout.PaddingValues(vertical = 10.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                for (group in groups) {
                    item {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(group.uppercase(), style = MaterialTheme.typography.labelSmall, color = Rd.Dim, modifier = Modifier.weight(1f))
                            TextButton(onClick = { game.setGroup(group, true) }) { Text("All", color = Rd.Gold) }
                            Text("·", color = Rd.Dim)
                            TextButton(onClick = { game.setGroup(group, false) }) { Text("None", color = Rd.Dim) }
                        }
                    }
                    items(game.staticData.categories.filter { it.group == group }) { category ->
                        LayerRow(
                            name = category.name,
                            count = category.points.size,
                            checked = category.key in layers,
                            tint = category.tint.color(),
                            icon = MapSymbols.symbolFor(category),
                            onCheckedChange = { game.toggleLayer(category.key) },
                        )
                    }
                }
                item {
                    Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.padding(top = 6.dp)) {
                        Text("NEARBY (LIVE)", style = MaterialTheme.typography.labelSmall, color = Rd.Dim, modifier = Modifier.weight(1f))
                        TextButton(onClick = { game.setGroup("Nearby (live)", true) }) { Text("All", color = Rd.Gold) }
                        Text("·", color = Rd.Dim)
                        TextButton(onClick = { game.setGroup("Nearby (live)", false) }) { Text("None", color = Rd.Dim) }
                    }
                }
                items(LiveKind.entries) { kind ->
                    LayerRow(
                        name = kind.displayName,
                        count = liveCounts[kind.key] ?: 0,
                        checked = kind.key in layers,
                        tint = kind.liveColor(),
                        icon = MapSymbols.symbolFor(kind),
                        onCheckedChange = { game.toggleLayer(kind.key) },
                    )
                }
                item {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(13.dp))
                            .background(Rd.Leather.copy(alpha = 0.55f))
                            .clickable(onClick = onSpecies)
                            .padding(12.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Icon(Icons.Filled.Search, contentDescription = null, tint = Rd.Gold, modifier = Modifier.size(18.dp))
                        Column(Modifier.weight(1f).padding(start = 9.dp)) {
                            Text("Animal species", style = MaterialTheme.typography.bodyMedium, color = Rd.Parchment)
                            Text(game.speciesFilterSummary(), style = MaterialTheme.typography.labelSmall, color = Rd.Dim)
                        }
                        Text("Filter", style = MaterialTheme.typography.labelSmall, color = Rd.Gold)
                    }
                }
            }
            TextButton(onClick = onDismiss, modifier = Modifier.fillMaxWidth()) { Text("Done", color = Rd.Gold) }
            Spacer(Modifier.height(12.dp))
        }
    }
}

@Composable
private fun LayerRow(
    name: String,
    count: Int,
    checked: Boolean,
    tint: Color,
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    onCheckedChange: () -> Unit,
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(12.dp))
            .background(Rd.Leather.copy(alpha = 0.48f))
            .clickable(onClick = onCheckedChange)
            .padding(horizontal = 8.dp, vertical = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Checkbox(
            checked = checked,
            onCheckedChange = { onCheckedChange() },
            colors = CheckboxDefaults.colors(checkedColor = Rd.Gold, uncheckedColor = Rd.Dim, checkmarkColor = Rd.Ink),
        )
        Icon(icon, contentDescription = null, tint = tint, modifier = Modifier.size(17.dp))
        Text(
            text = name,
            style = MaterialTheme.typography.bodyMedium,
            color = Rd.ParchmentDim,
            modifier = Modifier.weight(1f).padding(start = 8.dp),
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
        Text(count.toString(), style = MaterialTheme.typography.labelSmall, color = Rd.Dim)
    }
}

@Composable
fun MapPlacesSheet(
    container: AppContainer,
    onFly: (WorldPoint, String) -> Unit,
    onWaypoint: (WorldPoint, String) -> Unit,
    onDismiss: () -> Unit,
) {
    val game = container.game
    var query by rememberSaveable { mutableStateOf("") }
    val player = game.state.value?.playerPoint
    val all = game.staticData.categories.flatMap { category -> category.points.map { category to it } }
    val needle = query.trim().lowercase()
    val results = all
        .filter { (category, poi) ->
            needle.isEmpty() || poi.name.lowercase().contains(needle) || category.name.lowercase().contains(needle)
        }
        .sortedBy { (_, poi) -> player?.distanceTo(poi.point) ?: 0.0 }
        .take(if (needle.isEmpty()) 80 else 200)

    ModalBottomSheet(onDismissRequest = onDismiss, containerColor = Rd.Ink) {
        Column(Modifier.fillMaxWidth().padding(horizontal = 18.dp)) {
            Text("PLACES", style = MaterialTheme.typography.labelMedium, color = Rd.Gold)
            Text("Find a place", style = MaterialTheme.typography.displaySmall, color = Rd.Parchment)
            GoldRule(Modifier.padding(vertical = 8.dp))
            OutlinedTextField(
                value = query,
                onValueChange = { query = it },
                modifier = Modifier.fillMaxWidth(),
                singleLine = true,
                placeholder = { Text("Search shops, collectibles, sights…", color = Rd.Dim) },
                leadingIcon = { Icon(Icons.Filled.Search, contentDescription = null, tint = Rd.Gold) },
                colors = TextFieldDefaults.colors(
                    focusedContainerColor = Rd.Leather.copy(alpha = 0.5f),
                    unfocusedContainerColor = Rd.Leather.copy(alpha = 0.5f),
                    focusedTextColor = Rd.Parchment,
                    unfocusedTextColor = Rd.Parchment,
                    focusedIndicatorColor = Rd.Gold.copy(alpha = 0.4f),
                    unfocusedIndicatorColor = Rd.Parchment.copy(alpha = 0.08f),
                ),
                shape = RoundedCornerShape(12.dp),
            )
            LazyColumn(
                modifier = Modifier.height(520.dp),
                contentPadding = androidx.compose.foundation.layout.PaddingValues(vertical = 8.dp),
                verticalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                items(results, key = { (_, poi) -> poi.id }) { (category, poi) ->
                    PlaceRow(
                        title = poi.name,
                        subtitle = category.name,
                        distance = player?.let { "${dev.golubaca.rdr2companion.data.Fmt.distance(it.distanceTo(poi.point))}" },
                        tint = category.tint.color(),
                        onFly = { onFly(poi.point, poi.name) },
                        onWaypoint = { onWaypoint(poi.point, poi.name) },
                    )
                }
            }
            TextButton(onClick = onDismiss, modifier = Modifier.fillMaxWidth()) { Text("Close", color = Rd.Gold) }
            Spacer(Modifier.height(12.dp))
        }
    }
}

@Composable
private fun PlaceRow(
    title: String,
    subtitle: String,
    distance: String?,
    tint: Color,
    onFly: () -> Unit,
    onWaypoint: () -> Unit,
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(12.dp))
            .background(Rd.Leather.copy(alpha = 0.5f))
            .clickable(onClick = onFly)
            .padding(horizontal = 11.dp, vertical = 9.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.size(8.dp).background(tint, CircleShape))
        Column(Modifier.weight(1f).padding(start = 9.dp)) {
            Text(title, style = MaterialTheme.typography.bodyMedium, color = Rd.Parchment, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text(subtitle, style = MaterialTheme.typography.labelSmall, color = Rd.Dim)
        }
        if (distance != null) Text(distance, style = MaterialTheme.typography.labelSmall, color = Rd.Gold)
        TextButton(onClick = onWaypoint) { Text("Flag", color = Rd.Gold, style = MaterialTheme.typography.labelSmall) }
    }
}

@Composable
fun MapNearbySheet(
    container: AppContainer,
    onFly: (WorldPoint, String) -> Unit,
    onWaypoint: (WorldPoint, String) -> Unit,
    onDismiss: () -> Unit,
) {
    val game = container.game
    val nearby by game.nearby.collectAsStateWithLifecycle()
    val player = game.state.value?.playerPoint
    val nearbyItems = nearby
        .filter { game.isLiveVisible(it) }
        .sortedBy { item -> player?.distanceTo(item.point) ?: 0.0 }

    ModalBottomSheet(onDismissRequest = onDismiss, containerColor = Rd.Ink) {
        Column(Modifier.fillMaxWidth().padding(horizontal = 18.dp)) {
            Text("NEARBY", style = MaterialTheme.typography.labelMedium, color = Rd.Gold)
            Text("What is loaded around you", style = MaterialTheme.typography.displaySmall, color = Rd.Parchment)
            GoldRule(Modifier.padding(vertical = 8.dp))
            Text(
                "The plugin rescans loaded animals, fish, horses, plants and loot about once a second.",
                style = MaterialTheme.typography.bodySmall,
                color = Rd.Dim,
            )
            LazyColumn(
                modifier = Modifier.height(540.dp),
                contentPadding = androidx.compose.foundation.layout.PaddingValues(vertical = 8.dp),
                verticalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                if (nearbyItems.isEmpty()) {
                    item { Text("Nothing loaded nearby right now.", color = Rd.Dim, modifier = Modifier.padding(12.dp)) }
                }
                items(nearbyItems, key = { it.id }) { item ->
                    NearbyRow(
                        item = item,
                        distance = player?.distanceTo(item.point),
                        onFly = { onFly(item.point, item.name) },
                        onWaypoint = { onWaypoint(item.point, item.name) },
                    )
                }
            }
            TextButton(onClick = onDismiss, modifier = Modifier.fillMaxWidth()) { Text("Close", color = Rd.Gold) }
            Spacer(Modifier.height(12.dp))
        }
    }
}

@Composable
private fun NearbyRow(
    item: NearbyItem,
    distance: Double?,
    onFly: () -> Unit,
    onWaypoint: () -> Unit,
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(12.dp))
            .background(Rd.Leather.copy(alpha = 0.5f))
            .clickable(onClick = onFly)
            .padding(horizontal = 11.dp, vertical = 9.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.size(8.dp).background(item.kind.liveColor(), CircleShape))
        Column(Modifier.weight(1f).padding(start = 9.dp)) {
            Text(item.name, style = MaterialTheme.typography.bodyMedium, color = if (item.dead) Rd.Dim else Rd.Parchment)
            Text(
                text = if (item.dead) "Dead · ${item.kind.displayName}" else item.kind.displayName,
                style = MaterialTheme.typography.labelSmall,
                color = Rd.Dim,
            )
        }
        if (item.quality >= 0 && (item.kind == LiveKind.ANIMAL || item.kind == LiveKind.PERFECT)) {
            Text("★".repeat(item.quality + 1), style = MaterialTheme.typography.labelSmall, color = Rd.Gold)
        }
        if (distance != null) Text(" ${dev.golubaca.rdr2companion.data.Fmt.distance(distance)}", style = MaterialTheme.typography.labelSmall, color = Rd.Dim)
        TextButton(onClick = onWaypoint) { Text("Flag", color = Rd.Gold, style = MaterialTheme.typography.labelSmall) }
    }
}

private data class SpeciesOption(val name: String, val kind: LiveKind)

@Composable
fun SpeciesFilterSheet(container: AppContainer, onDismiss: () -> Unit) {
    val game = container.game
    val nearby by game.nearby.collectAsStateWithLifecycle()
    val selected by game.speciesFilter.collectAsStateWithLifecycle()
    var query by rememberSaveable { mutableStateOf("") }

    val allSpecies = remember(game.staticData.pedModels) {
        game.staticData.pedModels.values
            .filter { it.kind == LiveKind.ANIMAL || it.kind == LiveKind.FISH || it.kind == LiveKind.HORSE }
            .associate { it.name to it.kind }
            .map { (name, kind) -> SpeciesOption(name, kind) }
            .sortedBy { it.name.lowercase() }
    }
    val counts = remember(nearby) {
        val result = mutableMapOf<String, Pair<Int, Int>>()
        for (item in nearby) {
            if (item.kind != LiveKind.ANIMAL && item.kind != LiveKind.PERFECT &&
                item.kind != LiveKind.FISH && item.kind != LiveKind.HORSE
            ) continue
            val current = result[item.name] ?: (0 to 0)
            result[item.name] = (current.first + 1) to (current.second + if (item.kind == LiveKind.PERFECT) 1 else 0)
        }
        result
    }
    val needle = query.trim().lowercase()
    fun matches(species: SpeciesOption): Boolean =
        needle.isEmpty() || species.name.lowercase().contains(needle)
    val nearbySpecies = allSpecies
        .filter { (counts[it.name]?.first ?: 0) > 0 && matches(it) }
        .sortedWith(compareByDescending<SpeciesOption> { counts[it.name]?.first ?: 0 }.thenBy { it.name.lowercase() })
    val otherSpecies = allSpecies.filter { (counts[it.name]?.first ?: 0) == 0 && matches(it) }
    val hasMatches = nearbySpecies.isNotEmpty() || otherSpecies.isNotEmpty()

    ModalBottomSheet(onDismissRequest = onDismiss, containerColor = Rd.Ink) {
        Column(Modifier.fillMaxWidth().padding(horizontal = 18.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text("HUNTING FILTER", style = MaterialTheme.typography.labelMedium, color = Rd.Gold)
                    Text("Animal filter", style = MaterialTheme.typography.displaySmall, color = Rd.Parchment)
                    Text(
                        text = if (selected.isEmpty()) "All species are shown" else "Showing ${game.speciesFilterSummary()} only",
                        style = MaterialTheme.typography.bodySmall,
                        color = Rd.Dim,
                    )
                }
                TextButton(onClick = { game.clearSpeciesFilter() }) { Text("Clear", color = Rd.Gold) }
            }
            GoldRule(Modifier.padding(vertical = 8.dp))
            OutlinedTextField(
                value = query,
                onValueChange = { query = it },
                modifier = Modifier.fillMaxWidth(),
                singleLine = true,
                placeholder = { Text("Search animals, fish & horses", color = Rd.Dim) },
                leadingIcon = { Icon(Icons.Filled.Search, contentDescription = null, tint = Rd.Gold) },
                colors = TextFieldDefaults.colors(
                    focusedContainerColor = Rd.Leather.copy(alpha = 0.5f),
                    unfocusedContainerColor = Rd.Leather.copy(alpha = 0.5f),
                    focusedTextColor = Rd.Parchment,
                    unfocusedTextColor = Rd.Parchment,
                    focusedIndicatorColor = Rd.Gold.copy(alpha = 0.4f),
                    unfocusedIndicatorColor = Rd.Parchment.copy(alpha = 0.08f),
                ),
                shape = RoundedCornerShape(12.dp),
            )
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 8.dp)
                    .clip(RoundedCornerShape(12.dp))
                    .background(Rd.Leather.copy(alpha = 0.55f))
                    .clickable { game.clearSpeciesFilter() }
                    .padding(horizontal = 11.dp, vertical = 9.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(9.dp),
            ) {
                Icon(
                    MapSymbols.symbolFor(LiveKind.ANIMAL),
                    contentDescription = null,
                    tint = Rd.Gold,
                    modifier = Modifier.size(18.dp),
                )
                Column(Modifier.weight(1f)) {
                    Text("All animals, fish & horses", style = MaterialTheme.typography.bodyMedium, color = Rd.Parchment)
                    Text("No species restriction", style = MaterialTheme.typography.labelSmall, color = Rd.Dim)
                }
                if (selected.isEmpty()) Text("✓", color = Rd.Gold)
            }
            Text(
                text = if (selected.isEmpty()) "Select one or more species to narrow the live layers."
                else "${selected.size} selected · ${game.speciesFilterSummary()}",
                style = MaterialTheme.typography.bodySmall,
                color = Rd.Dim,
                modifier = Modifier.padding(vertical = 6.dp),
            )
            LazyColumn(
                modifier = Modifier.height(470.dp),
                contentPadding = androidx.compose.foundation.layout.PaddingValues(vertical = 4.dp),
                verticalArrangement = Arrangement.spacedBy(3.dp),
            ) {
                if (!hasMatches) {
                    item {
                        Text(
                            "No species match \"$query\".",
                            style = MaterialTheme.typography.bodyMedium,
                            color = Rd.Dim,
                            modifier = Modifier.padding(12.dp),
                        )
                    }
                }
                if (query.isBlank()) {
                    speciesSection("NEARBY NOW", nearbySpecies, counts, selected, game)
                    speciesSection("ALL ANIMALS, FISH & HORSES", otherSpecies, counts, selected, game)
                } else {
                    speciesSection("MATCHES", nearbySpecies + otherSpecies, counts, selected, game)
                }
            }
            TextButton(onClick = onDismiss, modifier = Modifier.fillMaxWidth()) { Text("Done", color = Rd.Gold) }
            Spacer(Modifier.height(12.dp))
        }
    }
}

private fun androidx.compose.foundation.lazy.LazyListScope.speciesSection(
    title: String,
    species: List<SpeciesOption>,
    counts: Map<String, Pair<Int, Int>>,
    selected: Set<String>,
    game: dev.golubaca.rdr2companion.data.GameRepository,
) {
    if (species.isEmpty()) return
    item {
        Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.padding(top = 6.dp)) {
            Text(title, style = MaterialTheme.typography.labelSmall, color = Rd.Dim, modifier = Modifier.weight(1f))
            Text(species.size.toString(), style = MaterialTheme.typography.labelSmall, color = Rd.Dim.copy(alpha = 0.7f))
        }
    }
    items(species, key = { it.name }) { speciesOption ->
        val count = counts[speciesOption.name] ?: (0 to 0)
        val isSelected = speciesOption.name in selected
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(10.dp))
                .background(if (isSelected) Rd.Gold.copy(alpha = 0.12f) else Rd.Leather.copy(alpha = 0.42f))
                .clickable { game.toggleSpecies(speciesOption.name) }
                .padding(horizontal = 9.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(9.dp),
        ) {
            Icon(
                MapSymbols.symbolFor(speciesOption.kind),
                contentDescription = null,
                tint = speciesOption.kind.liveColor(),
                modifier = Modifier.size(18.dp),
            )
            Column(Modifier.weight(1f)) {
                Text(
                    speciesOption.name,
                    style = MaterialTheme.typography.bodyMedium,
                    color = if (isSelected) Rd.Parchment else Rd.ParchmentDim,
                )
                Text(
                    text = if (count.first == 0) "Not loaded nearby"
                    else "${count.first} nearby" + if (count.second > 0) " · ${count.second} perfect ★" else "",
                    style = MaterialTheme.typography.labelSmall,
                    color = Rd.Dim,
                )
            }
            if (isSelected) Text("✓", color = Rd.Gold)
        }
    }
}
