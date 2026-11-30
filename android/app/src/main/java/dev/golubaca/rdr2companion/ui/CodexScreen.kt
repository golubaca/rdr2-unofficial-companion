@file:OptIn(androidx.compose.material3.ExperimentalMaterial3Api::class)

package dev.golubaca.rdr2companion.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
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
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FilterChipDefaults
import androidx.compose.material3.Icon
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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import dev.golubaca.rdr2companion.AppContainer
import dev.golubaca.rdr2companion.data.AnimalGuide
import dev.golubaca.rdr2companion.data.CompendiumCategory
import dev.golubaca.rdr2companion.data.CompendiumEntry
import dev.golubaca.rdr2companion.data.FishGuide
import dev.golubaca.rdr2companion.data.PlantGuide
import dev.golubaca.rdr2companion.data.Status

private enum class CodexFilter { ALL, LOGGED, MISSING }

@Composable
fun CodexScreen(container: AppContainer) {
    val game = container.game
    val status by game.status.collectAsStateWithLifecycle()
    val seenKeys by game.compSeenKeys.collectAsStateWithLifecycle()
    var categoryKey by rememberSaveable { mutableStateOf("animals") }
    var query by rememberSaveable { mutableStateOf("") }
    var filter by rememberSaveable { mutableStateOf(CodexFilter.ALL) }
    var loggedFirst by rememberSaveable { mutableStateOf(false) }
    var selectedEntry by remember { mutableStateOf<CompendiumEntry?>(null) }

    val category = game.staticData.compendiumCategory(categoryKey)
    val entries = category?.entries ?: emptyList()
    val loggedCount = entries.count { game.compEntryLogged(it) }
    val scanProgress = if (game.staticData.compendiumPairs.isEmpty()) 1.0 else seenKeys.size.toDouble() / game.staticData.compendiumPairs.size
    val needle = query.trim().lowercase()
    val filtered = entries
        .filter { entry ->
            if (needle.isNotEmpty() && !entry.name.lowercase().contains(needle)) return@filter false
            when (filter) {
                CodexFilter.ALL -> true
                CodexFilter.LOGGED -> game.compEntryLogged(entry)
                CodexFilter.MISSING -> !game.compEntryLogged(entry)
            }
        }
        .let { list ->
            if (loggedFirst) list.sortedWith(compareBy<CompendiumEntry> { !game.compEntryLogged(it) }.thenBy { it.name })
            else list
        }

    ScreenBackdrop(glow = Rd.Sage) {
        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = androidx.compose.foundation.layout.PaddingValues(start = 16.dp, end = 16.dp, top = 16.dp, bottom = 28.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            item {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Row(verticalAlignment = Alignment.Top) {
                        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                            Text("COMPENDIUM", style = MaterialTheme.typography.labelMedium, color = Rd.Gold)
                            Text(if (categoryKey == "animals") "Animals" else category?.title ?: "Codex", style = MaterialTheme.typography.displaySmall, color = Rd.Parchment)
                            Text("Hunt, track and study every species", style = MaterialTheme.typography.bodySmall, color = Rd.Dim)
                        }
                        StatusChip(status)
                    }
                    if (scanProgress < 1.0) {
                        Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Text("READING FIELD NOTES", style = MaterialTheme.typography.labelSmall, color = Rd.Dim)
                                Spacer(Modifier.weight(1f))
                                Text("${(scanProgress * 100).toInt()}%", style = MaterialTheme.typography.labelSmall, color = Rd.Gold)
                            }
                            ProgressBar(scanProgress, color = Rd.Gold, height = 2)
                        }
                    }
                    GoldRule()
                }
            }

            item {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    for (kind in game.staticData.compendium) {
                        CompendiumTile(
                            category = kind,
                            logged = game.compDone(kind),
                            discovered = game.discoveredCount(kind.key),
                            modifier = Modifier.weight(1f),
                        )
                    }
                }
            }

            item {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Row(
                        modifier = Modifier.horizontalScroll(rememberScrollState()),
                        horizontalArrangement = Arrangement.spacedBy(6.dp),
                    ) {
                        for (kind in game.staticData.compendium) {
                            FilterChip(
                                selected = categoryKey == kind.key,
                                onClick = { categoryKey = kind.key },
                                label = { Text(kind.title, style = MaterialTheme.typography.labelSmall) },
                                colors = FilterChipDefaults.filterChipColors(
                                    selectedContainerColor = Rd.Gold.copy(alpha = 0.18f),
                                    selectedLabelColor = Rd.Gold,
                                    labelColor = Rd.Dim,
                                ),
                            )
                        }
                    }
                    OutlinedTextField(
                        value = query,
                        onValueChange = { query = it },
                        modifier = Modifier.fillMaxWidth(),
                        singleLine = true,
                        placeholder = { Text("Search ${category?.title?.lowercase() ?: "entries"}", color = Rd.Dim.copy(alpha = 0.6f)) },
                        leadingIcon = { Icon(Icons.Filled.Search, contentDescription = null, tint = Rd.Gold.copy(alpha = 0.8f)) },
                        colors = TextFieldDefaults.colors(
                            focusedContainerColor = Rd.Leather.copy(alpha = 0.55f),
                            unfocusedContainerColor = Rd.Leather.copy(alpha = 0.55f),
                            focusedIndicatorColor = Rd.Gold.copy(alpha = 0.4f),
                            unfocusedIndicatorColor = Rd.Parchment.copy(alpha = 0.08f),
                            focusedTextColor = Rd.Parchment,
                            unfocusedTextColor = Rd.Parchment,
                        ),
                        shape = RoundedCornerShape(12.dp),
                    )
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        FilterChip(
                            selected = filter == CodexFilter.ALL,
                            onClick = { filter = CodexFilter.ALL },
                            label = { Text("All", style = MaterialTheme.typography.labelSmall) },
                        )
                        FilterChip(
                            selected = filter == CodexFilter.LOGGED,
                            onClick = { filter = CodexFilter.LOGGED },
                            label = { Text("Logged $loggedCount", style = MaterialTheme.typography.labelSmall) },
                        )
                        FilterChip(
                            selected = filter == CodexFilter.MISSING,
                            onClick = { filter = CodexFilter.MISSING },
                            label = { Text("Missing ${entries.size - loggedCount}", style = MaterialTheme.typography.labelSmall) },
                        )
                        TextButton(onClick = { loggedFirst = !loggedFirst }) {
                            Text(if (loggedFirst) "Name order" else "Logged first", color = Rd.Gold, style = MaterialTheme.typography.labelSmall)
                        }
                    }
                }
            }

            items(filtered, key = { it.id }) { entry ->
                EntryRow(
                    entry = entry,
                    game = game,
                    onClick = { selectedEntry = entry },
                )
            }

            item {
                Text(
                    text = "Per-entry tallies come from watched game stats. The discovered count is the game's own compendium total.",
                    style = MaterialTheme.typography.bodySmall,
                    color = Rd.Dim.copy(alpha = 0.8f),
                    modifier = Modifier.padding(horizontal = 4.dp),
                )
            }
        }
    }

    selectedEntry?.let { entry ->
        ModalBottomSheet(
            onDismissRequest = { selectedEntry = null },
            containerColor = Rd.Ink,
        ) {
            EntryDetailSheet(container, entry)
        }
    }
}

@Composable
private fun CompendiumTile(
    category: CompendiumCategory,
    logged: Int,
    discovered: Int?,
    modifier: Modifier = Modifier,
) {
    Column(
        modifier = modifier
            .clip(RoundedCornerShape(14.dp))
            .background(Rd.Leather.copy(alpha = 0.62f))
            .padding(11.dp),
        verticalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        Text(category.title.uppercase(), style = MaterialTheme.typography.labelSmall, color = Rd.Dim)
        Text("$logged / ${category.entries.size}", style = MaterialTheme.typography.titleMedium, color = Rd.Parchment)
        Text(
            text = if (discovered != null) "$discovered discovered" else category.verb,
            style = MaterialTheme.typography.labelSmall,
            color = Rd.Gold.copy(alpha = 0.8f),
        )
    }
}

@Composable
private fun EntryRow(
    entry: CompendiumEntry,
    game: dev.golubaca.rdr2companion.data.GameRepository,
    onClick: () -> Unit,
) {
    val bases = basesFor(entry.category)
    val values = bases.mapNotNull { base ->
        game.compValue(base, entry)?.takeIf { it > 0 }?.let { base to it }
    }
    val logged = values.isNotEmpty()

    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(14.dp))
            .background(Rd.Leather.copy(alpha = 0.55f))
            .clickable(onClick = onClick)
            .padding(horizontal = 13.dp, vertical = 11.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Text(entry.name, style = MaterialTheme.typography.titleMedium, color = Rd.Parchment)
            Text(
                text = if (logged) {
                    values.joinToString(" · ") { (base, value) -> "${value.toInt()} ${labelFor(base)}" }
                } else {
                    "Not logged"
                },
                style = MaterialTheme.typography.bodySmall,
                color = if (logged) Rd.Gold.copy(alpha = 0.85f) else Rd.Dim,
            )
        }
        if (logged) {
            Box(
                modifier = Modifier
                    .size(26.dp)
                    .clip(CircleShape)
                    .background(Rd.Gold.copy(alpha = 0.14f)),
                contentAlignment = Alignment.Center,
            ) {
                Icon(Icons.Filled.Check, contentDescription = null, tint = Rd.Gold, modifier = Modifier.size(15.dp))
            }
        }
    }
}

@Composable
private fun EntryDetailSheet(container: AppContainer, entry: CompendiumEntry) {
    val game = container.game
    val guide = container.guideData
    val animal = if (entry.category == "animals") guide.group(entry.id) else null
    val fish = if (entry.category == "fish") guide.fish(entry.id) else null
    val plant = if (entry.category == "herbs") guide.plant(entry.id) else null
    val species = animal?.let { guide.bestSpecies(entry.name, it) }

    LazyColumn(
        modifier = Modifier
            .fillMaxWidth()
            .height(620.dp)
            .padding(horizontal = 18.dp),
        contentPadding = androidx.compose.foundation.layout.PaddingValues(bottom = 28.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        item {
            RemoteImage(
                url = animal?.photo ?: fish?.photo ?: species?.photo,
                modifier = Modifier
                    .fillMaxWidth()
                    .height(210.dp),
                contentDescription = entry.name,
            )
        }
        item {
            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(7.dp)) {
                    Text(entry.name, style = MaterialTheme.typography.displaySmall, color = Rd.Parchment, modifier = Modifier.weight(1f))
                    if (animal?.legendary == true || entry.isLegendary) Pill("LEGENDARY", Rd.Gold)
                }
                Text(
                    text = animal?.className ?: if (entry.category == "fish") "Fish" else if (entry.category == "herbs") "Plant" else "Compendium entry",
                    style = MaterialTheme.typography.labelSmall,
                    color = Rd.Dim,
                )
            }
        }
        item {
            Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Text(
                    text = "YOUR TALLIES",
                    style = MaterialTheme.typography.labelSmall,
                    color = Rd.Dim,
                )
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    for (base in basesFor(entry.category)) {
                        val value = game.compValue(base, entry)
                        InfoTile(
                            label = labelFor(base).uppercase(),
                            value = value?.toInt()?.toString() ?: "—",
                            tint = if ((value ?: 0.0) > 0) Rd.Gold else Rd.Dim,
                            modifier = Modifier.weight(1f),
                        )
                    }
                }
            }
        }
        if (animal != null) {
            item {
                GuideTextCard(
                    title = "Field notes",
                    text = animal.description.ifBlank { animal.shortDescription },
                )
            }
            item {
                GuideTextCard(
                    title = "Clean kill",
                    text = species?.cleanKill ?: species?.weapon ?: animal.shortDescription,
                )
            }
            item {
                GuideTextCard(
                    title = "Habitat",
                    text = listOfNotNull(
                        animal.location?.best,
                        animal.location?.region,
                        animal.location?.time,
                        animal.habitat.ifBlank { null },
                    ).joinToString(" · ").ifBlank { "Habitat notes unavailable." },
                )
            }
            if (animal.uses.isNotEmpty()) {
                item {
                    DetailCard(title = "Used for") {
                        for (use in animal.uses.take(8)) {
                            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                Text("${use.item} · ${use.sourceLabel}", style = MaterialTheme.typography.bodyMedium, color = Rd.Parchment)
                                Text(
                                    text = use.requirementsText.ifBlank { use.ingredients.joinToString(" · ") { "${it.quantity}× ${it.name}" } },
                                    style = MaterialTheme.typography.bodySmall,
                                    color = Rd.Dim,
                                )
                            }
                        }
                    }
                }
            }
        }
        if (fish != null) {
            item { GuideTextCard(title = "Field notes", text = fish.description.ifBlank { fish.shortDescription }) }
        }
        if (plant != null) {
            item { GuideTextCard(title = "Field notes", text = plant.description) }
            item { GuideTextCard(title = "Latin name", text = plant.latinName.ifBlank { "Unknown" }) }
            if (plant.comment.isNotBlank()) item { GuideTextCard(title = "Comment", text = plant.comment) }
        }
        if (animal == null && fish == null && plant == null) {
            item {
                Text(
                    text = "No field-guide page is mapped to this compendium entry yet.",
                    style = MaterialTheme.typography.bodyMedium,
                    color = Rd.Dim,
                )
            }
        }
    }
}

@Composable
private fun GuideTextCard(title: String, text: String) {
    DetailCard(title = title) {
        Text(text.ifBlank { "No notes available." }, style = MaterialTheme.typography.bodyMedium, color = Rd.ParchmentDim)
    }
}

private fun basesFor(category: String): List<String> = when (category) {
    "animals" -> listOf("KILLED", "SKINNED", "TRACKED")
    "fish" -> listOf("CAUGHT")
    "herbs" -> listOf("PICK")
    else -> emptyList()
}

private fun labelFor(base: String): String = when (base) {
    "KILLED" -> "killed"
    "SKINNED" -> "skinned"
    "TRACKED" -> "tracked"
    "CAUGHT" -> "caught"
    "PICK" -> "picked"
    else -> base.lowercase()
}
