package dev.golubaca.rdr2companion.data

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.doubleOrNull
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.contentOrNull

enum class MapTint {
    GOLD, COPPER, SAGE, RUST, GREEN, BLUE, RED, PARCHMENT, PURPLE
}

enum class LiveKind(val key: String, val displayName: String) {
    HORSE("live_horse", "Horses"),
    ANIMAL("live_animal", "Animals"),
    PERFECT("live_perfect", "Perfect animals"),
    FISH("live_fish", "Fish"),
    PLANT("live_plant", "Plants"),
    GOLD("live_gold", "Gold"),
    MONEY("live_money", "Money"),
    ;

    companion object {
        fun fromKey(key: String): LiveKind? = entries.firstOrNull { it.key == key }
    }
}

data class POI(
    val id: String,
    val name: String,
    val point: WorldPoint,
)

data class MapCategory(
    val group: String,
    val key: String,
    val name: String,
    val icon: String,
    val points: List<POI>,
) {
    val tint: MapTint
        get() = when (group) {
            "Shops" -> MapTint.COPPER
            "Hunting & Treasure" -> MapTint.GOLD
            "Collectibles" -> MapTint.SAGE
            "Points of Interest" -> MapTint.RUST
            else -> MapTint.PARCHMENT
        }
}

data class CompendiumEntry(
    val id: String,
    val name: String,
    val category: String,
) {
    val isLegendary: Boolean get() = name.startsWith("Legendary") // the id misses some (at_gator_bull, at_buffalo_tatanka)
}

data class CompendiumCategory(
    val key: String,
    val title: String,
    val verb: String,
    val entries: List<CompendiumEntry>,
)

data class CompendiumPair(
    val base: String,
    val entryID: String,
    val category: String,
) {
    val key: String get() = "$base|$entryID"
}

data class PedModel(
    val kind: LiveKind,
    val name: String,
)

class StaticData(private val files: DataFiles) {
    private val json = Json {
        ignoreUnknownKeys = true
        isLenient = true
        explicitNulls = false
        coerceInputValues = true
    }

    /** One load of the data files. [reload] swaps in a new one; Compose redraws whatever read the old one. */
    private inner class Loaded {
        val categories: List<MapCategory> by lazy { loadCategories() }
        val compendium: List<CompendiumCategory> by lazy { loadCompendium() }
        val compendiumPairs: List<CompendiumPair> by lazy {
            compendium.flatMap { category ->
                val bases = when (category.key) {
                    "animals" -> listOf("KILLED", "SKINNED", "TRACKED")
                    "fish" -> listOf("CAUGHT")
                    "herbs" -> listOf("PICK")
                    else -> emptyList()
                }
                category.entries.flatMap { entry -> bases.map { base -> CompendiumPair(base, entry.id, category.key) } }
            }
        }
        val compendiumKeys: Set<String> by lazy { compendiumPairs.map { it.key }.toSet() }
        val pedModels: Map<Long, PedModel> by lazy { loadPedModels() }
        val plantModels: Map<String, String> by lazy { loadPlantModels() }
        val plantNames: Map<String, String> by lazy {
            compendium.firstOrNull { it.key == "herbs" }?.entries?.associate { it.id to it.name } ?: emptyMap()
        }
        val defaultLayerKeys: Set<String> by lazy {
            categories.filter { it.group == "Shops" }.map { it.key }.toSet() + setOf(
                LiveKind.PERFECT.key,
                LiveKind.HORSE.key,
                LiveKind.PLANT.key,
                LiveKind.GOLD.key,
                LiveKind.MONEY.key,
            )
        }
    }

    private var loaded by mutableStateOf(Loaded())

    fun reload() {
        loaded = Loaded()
    }

    val categories: List<MapCategory> get() = loaded.categories
    val compendium: List<CompendiumCategory> get() = loaded.compendium
    val compendiumPairs: List<CompendiumPair> get() = loaded.compendiumPairs
    val compendiumKeys: Set<String> get() = loaded.compendiumKeys
    val pedModels: Map<Long, PedModel> get() = loaded.pedModels

    /** Plant object model -> herb compendium id. One plant is several objects (stalks, flowers). */
    val plantModels: Map<String, String> get() = loaded.plantModels
    val plantNames: Map<String, String> get() = loaded.plantNames

    /** Everything to send with watchObjects. Gold and money first: plugins before 1.1.0 keep only 128 names. */
    val watchedObjectModels: List<String> get() = liveObjectModels + plantModels.keys
    val defaultLayerKeys: Set<String> get() = loaded.defaultLayerKeys

    val liveObjectModels: List<String> = listOf(
        "s_pickup_goldbar01x", "s_pickup_goldbar02x", "p_inv_treasuregoldbar01x", "p_inv_treasuregoldbar02x",
        "p_goldstack01x", "p_inv_treasuregoldcross01x", "p_goldnugget01x", "p_goldnugget02x", "p_goldnugget03x",
        "p_goldnugget04x", "p_goldnuggetgroup01x", "p_moneybag01x", "p_moneybag04x", "p_moneybag05x",
        "p_moneybaggen02x", "p_moneystack01x", "p_moneystack02x", "p_moneystack03x", "p_worm_moneystack01x",
        "p_coinstack01", "p_coinstack02",
    )

    val liveObjectKind: Map<String, LiveKind> by lazy {
        liveObjectModels.associateWith { model ->
            if (model.contains("gold") || model.contains("nugget")) LiveKind.GOLD else LiveKind.MONEY
        }
    }

    fun objectLabel(model: String): String = when {
        model.contains("goldbar") -> "Gold bar"
        model.contains("nugget") -> "Gold nugget"
        model.contains("goldstack") -> "Gold stack"
        model.contains("goldcross") -> "Gold cross"
        model.contains("moneybag") -> "Money bag"
        model.contains("coin") -> "Coins"
        else -> "Money"
    }

    fun compendiumCategory(forKey: String): CompendiumCategory? = compendium.firstOrNull { it.key == forKey }

    @Serializable
    private data class RawCategory(
        val group: String,
        val key: String,
        val name: String,
        val icon: String = "",
        val points: List<JsonArray> = emptyList(),
    )

    private fun loadCategories(): List<MapCategory> {
        val raw = runCatching {
            json.decodeFromString<List<RawCategory>>(files.read("locations.json"))
        }.getOrDefault(emptyList())
        return raw.map { category ->
            val points = category.points.mapIndexedNotNull { index, row ->
                runCatching {
                    POI(
                        id = "${category.key}#$index",
                        name = row[2].jsonPrimitive.contentOrNull ?: category.name,
                        point = WorldPoint(
                            x = row[0].jsonPrimitive.doubleOrNull ?: return@runCatching null,
                            y = row[1].jsonPrimitive.doubleOrNull ?: return@runCatching null,
                        ),
                    )
                }.getOrNull()
            }
            MapCategory(category.group, category.key, category.name, category.icon, points)
        }
    }

    private fun loadCompendium(): List<CompendiumCategory> {
        val raw = runCatching {
            json.decodeFromString<Map<String, List<List<String>>>>(files.read("compendium.json"))
        }.getOrDefault(emptyMap())
        return listOf("animals", "fish", "herbs").mapNotNull { key ->
            val rows = raw[key] ?: return@mapNotNull null
            val meta = Catalogue.compendiumKinds[key] ?: return@mapNotNull null
            val entries = rows.mapNotNull { row ->
                if (row.size < 2) null else CompendiumEntry(row[0], row[1], key)
            }
            CompendiumCategory(key, meta.title, meta.verb, entries)
        }
    }

    private fun loadPlantModels(): Map<String, String> {
        val rows = runCatching {
            json.decodeFromString<List<List<String>>>(files.read("plant_models.json"))
        }.getOrDefault(emptyList())
        return rows.filter { it.size >= 2 }.associate { it[0] to it[1] }
    }

    private fun loadPedModels(): Map<Long, PedModel> {
        val raw = runCatching {
            json.decodeFromString<Map<String, List<String>>>(files.read("ped_models.json"))
        }.getOrDefault(emptyMap())
        return buildMap {
            for ((hash, value) in raw) {
                if (value.size < 2) continue
                val numeric = hash.toLongOrNull() ?: continue
                val kind = when (value[0]) {
                    "horse" -> LiveKind.HORSE
                    "fish" -> LiveKind.FISH
                    else -> LiveKind.ANIMAL
                }
                put(numeric, PedModel(kind, value[1]))
            }
        }
    }
}
