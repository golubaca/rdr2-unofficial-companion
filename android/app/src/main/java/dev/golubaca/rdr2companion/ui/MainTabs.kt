package dev.golubaca.rdr2companion.ui

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Book
import androidx.compose.material.icons.filled.Build
import androidx.compose.material.icons.filled.Map
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.Pets
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import dev.golubaca.rdr2companion.AppContainer

enum class AppTab(val label: String, val icon: ImageVector) {
    MAP("Map", Icons.Filled.Map),
    CHARACTER("Arthur", Icons.Filled.Person),
    JOURNAL("Journal", Icons.Filled.Book),
    CODEX("Animals", Icons.Filled.Pets),
    CRAFTING("Crafting", Icons.Filled.Build),
}

@Composable
fun MainTabs(container: AppContainer, modifier: Modifier = Modifier) {
    var tab by rememberSaveable { mutableStateOf(AppTab.MAP) }

    Scaffold(
        modifier = modifier,
        containerColor = Rd.InkDeep,
        bottomBar = {
            NavigationBar(containerColor = Rd.Ink) {
                for (item in AppTab.entries) {
                    NavigationBarItem(
                        selected = tab == item,
                        onClick = { tab = item },
                        icon = { Icon(item.icon, contentDescription = item.label) },
                        label = {
                            Text(
                                text = item.label,
                                style = MaterialTheme.typography.labelSmall,
                            )
                        },
                        colors = NavigationBarItemDefaults.colors(
                            selectedIconColor = Rd.Gold,
                            selectedTextColor = Rd.Gold,
                            unselectedIconColor = Rd.Dim,
                            unselectedTextColor = Rd.Dim,
                            indicatorColor = Rd.Gold.copy(alpha = 0.12f),
                        ),
                    )
                }
            }
        },
    ) { padding ->
        when (tab) {
            AppTab.MAP -> MapScreen(
                container,
                Modifier
                    .fillMaxSize()
                    .padding(top = padding.calculateTopPadding(), bottom = padding.calculateBottomPadding()),
            )
            AppTab.CHARACTER -> Box(Modifier.padding(padding)) { CharacterScreen(container) }
            AppTab.JOURNAL -> Box(Modifier.padding(padding)) { JournalScreen(container) }
            AppTab.CODEX -> Box(Modifier.padding(padding)) { CodexScreen(container) }
            AppTab.CRAFTING -> Box(Modifier.padding(padding)) { CraftingScreen(container) }
        }
    }
}
