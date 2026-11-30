package dev.golubaca.rdr2companion.data

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

@Serializable
data class GuideAnimalsFile(
    val groups: List<AnimalGuide> = emptyList(),
    val compendiumToGroup: Map<String, String> = emptyMap(),
    val fish: List<FishGuide> = emptyList(),
    val plants: List<PlantGuide> = emptyList(),
)

@Serializable
data class AnimalGuide(
    val id: String,
    val name: String,
    val className: String = "",
    val legendary: Boolean = false,
    val photo: String? = null,
    val description: String = "",
    val shortDescription: String = "",
    val yields: String = "",
    val habitat: String = "",
    val location: AnimalHabitat? = null,
    val species: List<AnimalSpecies> = emptyList(),
    val uses: List<CraftUse> = emptyList(),
    val compendiumIds: List<String>? = null,
) {
    val primarySpecies: AnimalSpecies? get() = species.firstOrNull()
}

@Serializable
data class AnimalSpecies(
    val id: String,
    val name: String,
    val legendary: Boolean = false,
    val location: String = "",
    val region: String = "",
    val time: String = "",
    val weapon: String = "",
    val habitat: String = "",
    val bait: String = "",
    val behaviour: String = "",
    val warning: String = "",
    val craftKeys: List<String>? = null,
    val description: String = "",
    val shortDescription: String = "",
    val yields: String? = null,
    val cleanKill: String? = null,
    val photo: String? = null,
)

@Serializable
data class AnimalHabitat(
    val best: String? = null,
    val region: String? = null,
    val time: String? = null,
    val note: String? = null,
    val habitat: String? = null,
    val bait: String? = null,
    val behaviour: String? = null,
    val reset: String? = null,
    val warning: String? = null,
)

@Serializable
data class CraftIngredient(
    val name: String,
    val quantity: Int,
)

@Serializable
data class CraftUse(
    val source: String,
    val item: String,
    val set: String? = null,
    val benefit: String? = null,
    val requirementsText: String = "",
    val ingredients: List<CraftIngredient> = emptyList(),
    val symbol: String? = null,
) {
    val id: String get() = "$source|$item"
    val sourceLabel: String
        get() = when (source) {
            "camp" -> "Pearson"
            "trapper" -> "Trapper"
            "fence" -> "Fence"
            else -> source.replaceFirstChar { it.uppercase() }
        }
}

@Serializable
data class FishGuide(
    val id: String,
    val compendiumId: String,
    val name: String,
    val description: String = "",
    val shortDescription: String = "",
    val photo: String? = null,
    val symbol: String = "",
)

@Serializable
data class PlantGuide(
    val id: String,
    val compendiumId: String,
    val name: String,
    val description: String = "",
    val latinName: String = "",
    val comment: String = "",
    val symbol: String = "",
)

@Serializable
data class HorseGuide(
    val id: String,
    val name: String,
    val coat: String = "",
    val type: String = "",
    val location: String = "",
    val region: String = "",
    val time: String = "",
    val progression: String = "",
    val note: String = "",
    val stats: HorseStats? = null,
)

@Serializable
data class HorseStats(
    val health: Int? = null,
    val stamina: Int? = null,
    val speed: Int? = null,
    val accel: Int? = null,
    val handling: String? = null,
)

@Serializable
data class GuideCraftingFile(
    val trapper: List<CraftItem> = emptyList(),
    val trapperSets: List<TrapperSet> = emptyList(),
    val camp: List<CraftItem> = emptyList(),
    val talismans: List<CraftItem> = emptyList(),
    val recipes: List<CraftItem> = emptyList(),
    val materials: List<MaterialNeed> = emptyList(),
) {
    val allCraftItems: List<CraftItem> get() = trapper + camp + talismans + recipes
    val itemCount: Int get() = allCraftItems.size
}

@Serializable
data class CraftItem(
    val id: String,
    val name: String,
    val source: String,
    val category: String? = null,
    val benefit: String? = null,
    val set: String? = null,
    val requirementsText: String = "",
    val ingredients: List<CraftIngredient> = emptyList(),
    val price: String? = null,
    val symbol: String? = null,
) {
    val sourceLabel: String
        get() = when (source) {
            "camp" -> "Pearson"
            "trapper" -> "Trapper"
            "fence" -> "Fence"
            "recipe" -> "Craft / Cook"
            else -> source.replaceFirstChar { it.uppercase() }
        }
}

@Serializable
data class TrapperSet(
    val id: String,
    val name: String,
    val itemNames: List<String> = emptyList(),
    val ingredients: List<CraftIngredient> = emptyList(),
)

@Serializable
data class MaterialNeed(
    val name: String,
    val need: Int,
)

class GuideData(private val files: DataFiles) {
    private val json = Json {
        ignoreUnknownKeys = true
        isLenient = true
        explicitNulls = false
        coerceInputValues = true
    }

    /** One load of the guide files. [reload] swaps in a new one; Compose redraws whatever read the old one. */
    private inner class Loaded {
        val animals: GuideAnimalsFile by lazy { json.decodeFromString<GuideAnimalsFile>(files.read("guide_animals.json")) }
        val crafting: GuideCraftingFile by lazy { json.decodeFromString<GuideCraftingFile>(files.read("guide_crafting.json")) }
        val horses: List<HorseGuide> by lazy { json.decodeFromString<List<HorseGuide>>(files.read("guide_horses.json")) }
        val groupsByID: Map<String, AnimalGuide> by lazy { animals.groups.associateBy { it.id } }
        val fishByEntry: Map<String, FishGuide> by lazy { animals.fish.associateBy { it.compendiumId } }
        val plantsByEntry: Map<String, PlantGuide> by lazy { animals.plants.associateBy { it.compendiumId } }
    }

    private var loaded by mutableStateOf(Loaded())

    fun reload() {
        loaded = Loaded()
    }

    val animals: GuideAnimalsFile get() = loaded.animals
    val crafting: GuideCraftingFile get() = loaded.crafting
    val horses: List<HorseGuide> get() = loaded.horses
    val groupsByID: Map<String, AnimalGuide> get() = loaded.groupsByID
    val fishByEntry: Map<String, FishGuide> get() = loaded.fishByEntry
    val plantsByEntry: Map<String, PlantGuide> get() = loaded.plantsByEntry

    fun group(forCompendiumID: String): AnimalGuide? =
        animals.compendiumToGroup[forCompendiumID]?.let { groupsByID[it] }

    fun fish(forCompendiumID: String): FishGuide? = fishByEntry[forCompendiumID]

    fun plant(forCompendiumID: String): PlantGuide? = plantsByEntry[forCompendiumID]

    fun items(inSource: String): List<CraftItem> = when (inSource) {
        "trapper" -> crafting.trapper
        "camp" -> crafting.camp
        "fence" -> crafting.talismans
        "recipe" -> crafting.recipes
        else -> emptyList()
    }

    fun craftItem(forUse: CraftUse): CraftItem? =
        items(forUse.source).firstOrNull { it.name == forUse.item }

    fun items(forSet: TrapperSet): List<CraftItem> {
        val byName = crafting.trapper.associateBy { it.name }
        return forSet.itemNames.mapNotNull { byName[it] }
    }

    fun set(named: String): TrapperSet? = crafting.trapperSets.firstOrNull { it.name == named }

    fun bestSpecies(forEntryName: String, group: AnimalGuide): AnimalSpecies? {
        val entryTokens = tokens(forEntryName)
        val entryCompact = compact(forEntryName)
        var best: AnimalSpecies? = null
        var bestScore = Double.NEGATIVE_INFINITY
        for (species in group.species) {
            var score = tokens(species.name).intersect(entryTokens).size.toDouble()
            if (tokens(species.name).isNotEmpty() && entryTokens.isNotEmpty()) {
                score /= tokens(species.name).union(entryTokens).size.toDouble()
            }
            val speciesCompact = compact(species.name)
            when {
                speciesCompact == entryCompact -> score += 2
                speciesCompact.contains(entryCompact) || entryCompact.contains(speciesCompact) -> score += 0.35
            }
            if (!species.legendary && forEntryName.contains("legendary", ignoreCase = true)) score -= 0.5
            if (species.legendary && !forEntryName.contains("legendary", ignoreCase = true)) score -= 0.25
            if (score > bestScore) {
                bestScore = score
                best = species
            }
        }
        return if (bestScore > 0) best else group.primarySpecies
    }

    private fun tokens(value: String): Set<String> {
        val stopWords = setOf(
            "the", "a", "an", "legendary", "american", "wild", "domestic",
            "common", "northern", "southern", "eastern", "western", "small",
            "large", "little", "adult", "male", "female", "and", "of",
        )
        return value.lowercase()
            .replace("(", " ")
            .replace(")", " ")
            .split(Regex("[^a-z0-9]+"))
            .filter { it.isNotEmpty() && it !in stopWords }
            .toSet()
    }

    private fun compact(value: String): String =
        value.lowercase().replace("&", "and").split(Regex("[^a-z0-9]+")).joinToString("")
}
