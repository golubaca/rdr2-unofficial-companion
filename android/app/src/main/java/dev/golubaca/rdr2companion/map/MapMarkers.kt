package dev.golubaca.rdr2companion.map

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AccountBalance
import androidx.compose.material.icons.filled.AttachMoney
import androidx.compose.material.icons.filled.Checkroom
import androidx.compose.material.icons.filled.LocalFlorist
import androidx.compose.material.icons.filled.ContentCut
import androidx.compose.material.icons.filled.Diamond
import androidx.compose.material.icons.filled.Email
import androidx.compose.material.icons.filled.EmojiEvents
import androidx.compose.material.icons.filled.Forest
import androidx.compose.material.icons.filled.Hiking
import androidx.compose.material.icons.filled.LocalBar
import androidx.compose.material.icons.filled.LocalFireDepartment
import androidx.compose.material.icons.filled.LocalHospital
import androidx.compose.material.icons.filled.PhotoCamera
import androidx.compose.material.icons.filled.Place
import androidx.compose.material.icons.filled.QuestionMark
import androidx.compose.material.icons.filled.Restaurant
import androidx.compose.material.icons.filled.SetMeal
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.filled.Storefront
import androidx.compose.material.icons.filled.Water
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import dev.golubaca.rdr2companion.data.GameRepository
import dev.golubaca.rdr2companion.data.LiveKind
import dev.golubaca.rdr2companion.data.MapCategory
import dev.golubaca.rdr2companion.data.NearbyItem
import dev.golubaca.rdr2companion.data.WorldPoint
import dev.golubaca.rdr2companion.ui.color
import kotlin.math.hypot

data class MapMarker(
    val id: String,
    val point: WorldPoint,
    val screen: Offset,
    val title: String,
    val subtitle: String?,
    val symbol: ImageVector,
    val tint: Color,
    val glyph: String = "•",
    val liveKind: LiveKind? = null,
    val categoryKey: String? = null,
    val dead: Boolean = false,
    val quality: Int = -1,
) {
    val isLive: Boolean get() = liveKind != null
    val stars: String?
        get() = if (liveKind == LiveKind.ANIMAL || liveKind == LiveKind.PERFECT) {
            if (quality < 0) null
            else "★".repeat(quality + 1) + "☆".repeat((2 - quality).coerceAtLeast(0))
        } else null

    val label: String get() = if (title.length > 26) title.take(24) + "…" else title
}

object MapSymbols {
    fun symbolFor(category: MapCategory): ImageVector = when (category.key) {
        "stable" -> Icons.Filled.Forest
        "general_store" -> Icons.Filled.Storefront
        "gunsmith" -> Icons.Filled.Place
        "butcher" -> Icons.Filled.Restaurant
        "trapper" -> Icons.Filled.Forest
        "fence" -> Icons.Filled.Diamond
        "doctor" -> Icons.Filled.LocalHospital
        "saloon" -> Icons.Filled.LocalBar
        "post_office" -> Icons.Filled.Email
        "barber" -> Icons.Filled.ContentCut
        "tailor" -> Icons.Filled.Checkroom
        "photo_studio" -> Icons.Filled.PhotoCamera
        "tackle" -> Icons.Filled.SetMeal
        "legendary_animals" -> Icons.Filled.EmojiEvents
        "legendary_fish" -> Icons.Filled.SetMeal
        "treasure" -> Icons.Filled.AttachMoney
        "sp_dino_bones" -> Icons.Filled.Star
        "sp_dreamcatchers" -> Icons.Filled.QuestionMark
        "sp_rock_carvings" -> Icons.Filled.Hiking
        "sp_graves" -> Icons.Filled.AccountBalance
        "sp_orchid" -> Icons.Filled.Forest
        "sp_alligator_eggs" -> Icons.Filled.Water
        "sp_wilderness_chests" -> Icons.Filled.Diamond
        "sp_crayfish_holes" -> Icons.Filled.Water
        "cigarette_cards" -> Icons.Filled.Star
        "unique_weapons" -> Icons.Filled.LocalFireDepartment
        "hats" -> Icons.Filled.Star
        "rare_items" -> Icons.Filled.Diamond
        "mysteries" -> Icons.Filled.QuestionMark
        else -> Icons.Filled.Place
    }

    fun symbolFor(kind: LiveKind): ImageVector = when (kind) {
        LiveKind.HORSE -> Icons.Filled.Hiking
        LiveKind.ANIMAL -> Icons.Filled.Forest
        LiveKind.PERFECT -> Icons.Filled.Star
        LiveKind.FISH -> Icons.Filled.SetMeal
        LiveKind.PLANT -> Icons.Filled.LocalFlorist
        LiveKind.GOLD -> Icons.Filled.AttachMoney
        LiveKind.MONEY -> Icons.Filled.AccountBalance
    }
}

object MapMarkerFactory {
    fun markers(
        store: GameRepository,
        camera: MapCamera,
        size: Size,
        includeLive: Boolean = true,
    ): List<MapMarker> {
        if (size.width <= 1f || size.height <= 1f) return emptyList()
        val cull = Rect(-70f, -70f, size.width + 140f, size.height + 140f)
        val markers = mutableListOf<MapMarker>()

        for (category in store.staticData.categories) {
            if (!store.isEnabled(category.key)) continue
            val symbol = MapSymbols.symbolFor(category)
            for (poi in category.points) {
                val screen = camera.screenPoint(poi.point, size)
                if (!cull.contains(screen)) continue
                markers += MapMarker(
                    id = poi.id,
                    point = poi.point,
                    screen = screen,
                    title = poi.name,
                    subtitle = category.name,
                    symbol = symbol,
                    tint = category.tint.color(),
                    glyph = category.icon.ifBlank { "•" },
                    categoryKey = category.key,
                )
            }
        }

        if (includeLive) {
            val player = store.state.value?.playerPoint
            val riding = store.state.value?.horse?.riding == true
            val live = mutableListOf<MapMarker>()
            for (item in store.nearby.value) {
                if (!store.isEnabled(item.kind.key) || !store.isLiveVisible(item)) continue
                if (player != null) {
                    val distance = item.point.distanceTo(player)
                    if (riding && item.kind == LiveKind.HORSE && distance < 30) continue
                    if (distance < 3) continue
                }
                val screen = camera.screenPoint(item.point, size)
                if (!cull.contains(screen)) continue
                live += MapMarker(
                    id = "live-${item.id}",
                    point = item.point,
                    screen = screen,
                    title = item.name,
                    subtitle = if (item.dead) "Dead" else item.kind.displayName,
                    symbol = MapSymbols.symbolFor(item.kind),
                    tint = item.kind.color(),
                    glyph = glyphFor(item.kind),
                    liveKind = item.kind,
                    dead = item.dead,
                    quality = item.quality,
                )
            }
            if (live.size > 180) {
                val playerPoint = player ?: camera.center
                live.sortBy { it.point.distanceTo(playerPoint) }
                markers += live.take(180)
            } else {
                markers += live
            }
        }

        return markers
    }
}

fun LiveKind.color(): Color = when (this) {
    LiveKind.HORSE -> dev.golubaca.rdr2companion.ui.Rd.Copper
    LiveKind.ANIMAL -> dev.golubaca.rdr2companion.ui.Rd.Sage
    LiveKind.PERFECT -> dev.golubaca.rdr2companion.ui.Rd.Gold
    LiveKind.FISH -> dev.golubaca.rdr2companion.ui.Rd.Blue
    LiveKind.PLANT -> dev.golubaca.rdr2companion.ui.Rd.Purple
    LiveKind.GOLD -> dev.golubaca.rdr2companion.ui.Rd.Gold
    LiveKind.MONEY -> dev.golubaca.rdr2companion.ui.Rd.Green
}

private fun glyphFor(kind: LiveKind): String = when (kind) {
    LiveKind.HORSE -> "🐎"
    LiveKind.ANIMAL -> "🐾"
    LiveKind.PERFECT -> "⭐"
    LiveKind.FISH -> "🐟"
    LiveKind.PLANT -> "🌿"
    LiveKind.GOLD -> "💰"
    LiveKind.MONEY -> "💵"
}

fun NearbyItem.screen(camera: MapCamera, size: Size): Offset = camera.screenPoint(point, size)

fun MapMarker.hitDistance(screen: Offset): Float = hypot(screen.x - this.screen.x, screen.y - this.screen.y)
