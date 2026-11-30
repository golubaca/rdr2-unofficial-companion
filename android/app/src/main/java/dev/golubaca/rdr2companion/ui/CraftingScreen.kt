@file:OptIn(androidx.compose.material3.ExperimentalMaterial3Api::class)

package dev.golubaca.rdr2companion.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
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
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowBack
import androidx.compose.material.icons.filled.Build
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.ContentCut
import androidx.compose.material.icons.filled.Diamond
import androidx.compose.material.icons.filled.Forest
import androidx.compose.material.icons.filled.LocalFireDepartment
import androidx.compose.material.icons.filled.People
import androidx.compose.material.icons.filled.ShoppingBag
import androidx.compose.material3.Checkbox
import androidx.compose.material3.CheckboxDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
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
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import dev.golubaca.rdr2companion.AppContainer
import dev.golubaca.rdr2companion.data.CraftItem
import dev.golubaca.rdr2companion.data.PlantGuide

enum class CraftCategory(
    val title: String,
    val subtitle: String,
    val icon: ImageVector,
    val tint: Color,
) {
    TRAPPER("Trapper", "Garment sets & equipment", Icons.Filled.ContentCut, Rd.Copper),
    FENCE("Fence", "Trinkets & talismans", Icons.Filled.Diamond, Rd.Gold),
    PEARSON("Pearson", "Camp upgrades & satchels", Icons.Filled.People, Rd.Sage),
    PLANTS("Plants", "Locations, uses & effects", Icons.Filled.Forest, Rd.Green),
    RECIPES("Craft / Cook", "Campfire recipes & provisions", Icons.Filled.LocalFireDepartment, Rd.Red),
    COLLECTION("My Collection", "Collected items", Icons.Filled.CheckCircle, Rd.Blue),
}

@Composable
fun CraftingScreen(container: AppContainer) {
    val guide = container.guide
    val guideData = container.guideData
    val completed by guide.completed.collectAsStateWithLifecycle()
    var category by rememberSaveable { mutableStateOf<CraftCategory?>(null) }

    ScreenBackdrop(glow = Rd.Copper) {
        if (category == null) {
            Landing(
                container = container,
                completed = completed,
                onOpen = { category = it },
            )
        } else {
            CategoryView(
                container = container,
                category = category!!,
                completed = completed,
                onBack = { category = null },
            )
        }
    }
}

@Composable
private fun Landing(container: AppContainer, completed: Set<String>, onOpen: (CraftCategory) -> Unit) {
    val status by container.game.status.collectAsStateWithLifecycle()
    val allItems = container.guideData.crafting.allCraftItems
    val done = allItems.count { it.id in completed }

    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = androidx.compose.foundation.layout.PaddingValues(16.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        item {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Row(verticalAlignment = Alignment.Top) {
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Text("WORKSHOPS & VENDORS", style = MaterialTheme.typography.labelMedium, color = Rd.Gold)
                        Text("Crafting", style = MaterialTheme.typography.displaySmall, color = Rd.Parchment)
                        Text("What to hunt, what it makes, and what you still need", style = MaterialTheme.typography.bodySmall, color = Rd.Dim)
                    }
                    StatusChip(status)
                }
                GoldRule()
            }
        }
        item {
            DetailCard(title = "Progress", trailing = "$done / ${allItems.size}") {
                ProgressBar(if (allItems.isEmpty()) 0.0 else done.toDouble() / allItems.size, color = Rd.Copper, height = 8)
                Text(
                    "The game does not expose crafting progress through ScriptHook. This checklist is yours and is saved on the device.",
                    style = MaterialTheme.typography.bodySmall,
                    color = Rd.Dim,
                )
            }
        }
        items(CraftCategory.entries.toList()) { category ->
            val items = categoryItems(container, category, completed)
            val categoryDone = items.count { it.id in completed }
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(16.dp))
                    .background(Rd.Leather.copy(alpha = 0.62f))
                    .clickable { onOpen(category) }
                    .padding(14.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(11.dp),
            ) {
                Icon(category.icon, contentDescription = null, tint = category.tint, modifier = Modifier.size(24.dp))
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Text(category.title, style = MaterialTheme.typography.titleMedium, color = Rd.Parchment)
                    Text(category.subtitle, style = MaterialTheme.typography.bodySmall, color = Rd.Dim)
                }
                Text(
                    text = if (items.isEmpty()) "—" else "$categoryDone/${items.size}",
                    style = MaterialTheme.typography.labelSmall,
                    color = category.tint,
                )
            }
        }
        item {
            Text(
                text = "Data from the MIT-licensed RDR2 Field Ledger and the RDR2 Naturalist Almanac. Prices are shown where the source provides them.",
                style = MaterialTheme.typography.bodySmall,
                color = Rd.Dim.copy(alpha = 0.75f),
                modifier = Modifier.padding(horizontal = 4.dp),
            )
        }
    }
}

@Composable
private fun CategoryView(
    container: AppContainer,
    category: CraftCategory,
    completed: Set<String>,
    onBack: () -> Unit,
) {
    val guide = container.guide
    val items = categoryItems(container, category, completed)
    var selectedItem by remember { mutableStateOf<CraftItem?>(null) }
    val plants = if (category == CraftCategory.PLANTS) container.guideData.animals.plants else emptyList()

    Column(Modifier.fillMaxSize()) {
        Row(
            modifier = Modifier.padding(start = 8.dp, end = 16.dp, top = 14.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            IconButton(onClick = onBack) {
                Icon(Icons.Filled.ArrowBack, contentDescription = "Back", tint = Rd.Parchment)
            }
            Column(Modifier.weight(1f)) {
                Text(category.subtitle.uppercase(), style = MaterialTheme.typography.labelSmall, color = Rd.Gold)
                Text(category.title, style = MaterialTheme.typography.displaySmall, color = Rd.Parchment)
            }
            Text(
                text = if (items.isEmpty()) "" else "${items.count { it.id in completed }} / ${items.size}",
                style = MaterialTheme.typography.titleMedium,
                color = category.tint,
            )
        }
        GoldRule(Modifier.padding(horizontal = 16.dp, vertical = 10.dp))

        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = androidx.compose.foundation.layout.PaddingValues(start = 16.dp, end = 16.dp, bottom = 28.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            if (category == CraftCategory.PLANTS) {
                items(plants, key = { it.id }) { plant ->
                    PlantRow(plant)
                }
            } else if (category == CraftCategory.COLLECTION) {
                val doneItems = container.guide.completedItems()
                if (doneItems.isEmpty()) {
                    item { Text("Nothing collected yet. Check off an item to add it here.", color = Rd.Dim) }
                }
                items(doneItems, key = { it.id }) { item ->
                    CraftRow(
                        item = item,
                        checked = true,
                        onToggle = { guide.toggle(item) },
                        onOpen = { selectedItem = item },
                    )
                }
            } else {
                items(items, key = { it.id }) { item ->
                    CraftRow(
                        item = item,
                        checked = item.id in completed,
                        onToggle = { guide.toggle(item) },
                        onOpen = { selectedItem = item },
                    )
                }
            }
        }
    }

    selectedItem?.let { item ->
        ModalBottomSheet(
            onDismissRequest = { selectedItem = null },
            containerColor = Rd.Ink,
        ) {
            CraftItemDetail(container, item, onDismiss = { selectedItem = null })
        }
    }
}

@Composable
private fun CraftRow(item: CraftItem, checked: Boolean, onToggle: () -> Unit, onOpen: () -> Unit) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(13.dp))
            .background(Rd.Leather.copy(alpha = 0.55f))
            .clickable(onClick = onOpen)
            .padding(horizontal = 8.dp, vertical = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Checkbox(
            checked = checked,
            onCheckedChange = { onToggle() },
            colors = CheckboxDefaults.colors(
                checkedColor = Rd.Gold,
                uncheckedColor = Rd.Dim,
                checkmarkColor = Rd.Ink,
            ),
        )
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(item.name, style = MaterialTheme.typography.titleMedium, color = Rd.Parchment)
            Text(
                text = listOfNotNull(item.sourceLabel, item.set, item.category).distinct().joinToString(" · "),
                style = MaterialTheme.typography.bodySmall,
                color = Rd.Dim,
            )
        }
        item.price?.let {
            Text(it, style = MaterialTheme.typography.labelSmall, color = Rd.Gold)
        }
    }
}

@Composable
private fun PlantRow(plant: PlantGuide) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(13.dp))
            .background(Rd.Leather.copy(alpha = 0.55f))
            .padding(13.dp),
        verticalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        Text(plant.name, style = MaterialTheme.typography.titleMedium, color = Rd.Parchment)
        Text(plant.latinName, style = MaterialTheme.typography.labelSmall, color = Rd.Gold)
        Text(plant.description, style = MaterialTheme.typography.bodySmall, color = Rd.ParchmentDim, maxLines = 3)
    }
}

@Composable
private fun CraftItemDetail(container: AppContainer, item: CraftItem, onDismiss: () -> Unit) {
    val guide = container.guide
    val completed by guide.completed.collectAsStateWithLifecycle()
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 18.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Text(item.name, style = MaterialTheme.typography.displaySmall, color = Rd.Parchment)
        Text(
            text = listOfNotNull(item.sourceLabel, item.set, item.category).joinToString(" · "),
            style = MaterialTheme.typography.labelSmall,
            color = Rd.Gold,
        )
        GoldRule()
        item.benefit?.let {
            Text(it, style = MaterialTheme.typography.bodyMedium, color = Rd.ParchmentDim)
        }
        if (item.requirementsText.isNotBlank()) {
            Text(item.requirementsText, style = MaterialTheme.typography.bodySmall, color = Rd.Dim)
        }
        if (item.ingredients.isNotEmpty()) {
            DetailCard(title = "Ingredients") {
                for (ingredient in item.ingredients) {
                    LedgerRow(ingredient.name, "${ingredient.quantity}×")
                }
            }
        }
        item.price?.let { Text("Price: $it", style = MaterialTheme.typography.bodyMedium, color = Rd.Gold) }
        Row(verticalAlignment = Alignment.CenterVertically) {
            Checkbox(
                checked = item.id in completed,
                onCheckedChange = { guide.toggle(item) },
                colors = CheckboxDefaults.colors(checkedColor = Rd.Gold, uncheckedColor = Rd.Dim, checkmarkColor = Rd.Ink),
            )
            Text(
                text = if (item.id in completed) "Collected" else "Mark as collected",
                style = MaterialTheme.typography.bodyMedium,
                color = Rd.ParchmentDim,
            )
        }
        TextButton(onClick = onDismiss) { Text("Done", color = Rd.Gold) }
        Spacer(Modifier.height(18.dp))
    }
}

private fun categoryItems(container: AppContainer, category: CraftCategory, completed: Set<String>): List<CraftItem> {
    val data = container.guideData
    return when (category) {
        CraftCategory.TRAPPER -> data.crafting.trapper
        CraftCategory.FENCE -> data.crafting.talismans
        CraftCategory.PEARSON -> data.crafting.camp
        CraftCategory.RECIPES -> data.crafting.recipes
        CraftCategory.PLANTS -> emptyList()
        CraftCategory.COLLECTION -> data.crafting.allCraftItems.filter { it.id in completed }
    }
}
