package dev.golubaca.rdr2companion.map

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import dev.golubaca.rdr2companion.data.WorldPoint
import kotlin.math.ceil
import kotlin.math.floor
import kotlin.math.log2
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.roundToInt

/**
 * Maps RDR2 world coordinates to screen points for a north-up, Leaflet-style map.
 *
 *     lng = 0.01552 * x + 111.29
 *     lat = 0.01552 * y - 63.6
 *
 * One world metre is PROJECTION * 2^zoom screen points.
 */
data class MapCamera(
    val center: WorldPoint,
    val zoom: Double,
) {
    val pointsPerWorldUnit: Double get() = PROJECTION * 2.0.pow(zoom)

    fun screenPoint(point: WorldPoint, size: Size): Offset = Offset(
        x = (size.width / 2 + (point.x - center.x) * pointsPerWorldUnit).toFloat(),
        y = (size.height / 2 - (point.y - center.y) * pointsPerWorldUnit).toFloat(),
    )

    fun worldPoint(screen: Offset, size: Size): WorldPoint = WorldPoint(
        x = center.x + (screen.x - size.width / 2) / pointsPerWorldUnit,
        y = center.y - (screen.y - size.height / 2) / pointsPerWorldUnit,
    )

    fun panned(translation: Offset): MapCamera {
        val scale = pointsPerWorldUnit
        return copy(
            center = WorldPoint(
                x = center.x - translation.x / scale,
                y = center.y + translation.y / scale,
            ),
        )
    }

    fun zoomed(target: Double, anchor: Offset, size: Size): MapCamera {
        val anchoredWorld = worldPoint(anchor, size)
        val next = copy(zoom = min(MAX_ZOOM, max(fitZoom(size), target)))
        val after = next.screenPoint(anchoredWorld, size)
        val scale = next.pointsPerWorldUnit
        return next.copy(
            center = WorldPoint(
                x = next.center.x + (after.x - anchor.x) / scale,
                y = next.center.y + (after.y - anchor.y) / scale,
            ),
        ).clamped(size)
    }

    fun clamped(size: Size): MapCamera {
        if (size.width <= 1f || size.height <= 1f) return this
        var next = copy(zoom = min(MAX_ZOOM, max(fitZoom(size), zoom)))
        val scale = next.pointsPerWorldUnit
        val halfWidth = size.width / (2 * scale)
        val halfHeight = size.height / (2 * scale)
        next = if (MAP_WIDTH_WORLD <= halfWidth * 2) {
            next.copy(center = next.center.copy(x = (MIN_X + MAX_X) / 2))
        } else {
            next.copy(center = next.center.copy(x = min(MAX_X - halfWidth, max(MIN_X + halfWidth, next.center.x))))
        }
        next = if (MAP_HEIGHT_WORLD <= halfHeight * 2) {
            next.copy(center = next.center.copy(y = (MIN_Y + MAX_Y) / 2))
        } else {
            next.copy(center = next.center.copy(y = min(MAX_Y - halfHeight, max(MIN_Y + halfHeight, next.center.y))))
        }
        return next
    }

    fun centered(on: WorldPoint, zoom: Double? = null, size: Size): MapCamera {
        val next = copy(center = on, zoom = zoom ?: this.zoom)
        return next.clamped(size)
    }

    fun tileKeys(size: Size, overscan: Int = 1): List<TileKey> {
        val sourceZoom = max(MIN_LAYER_ZOOM, min(MAX_LAYER_ZOOM, zoom.roundToInt()))
        val tileScale = 2.0.pow(zoom - sourceZoom)
        val tileSize = 256 * tileScale
        if (tileSize <= 2) return emptyList()

        val mapOrigin = screenPoint(WorldPoint(MIN_X, MAX_Y), size)
        val minTileX = max(0, floor((-mapOrigin.x) / tileSize).toInt() - overscan)
        val maxTileX = min(tileCountX(sourceZoom) - 1, floor((size.width - mapOrigin.x) / tileSize).toInt() + overscan)
        val minTileY = max(0, floor((-mapOrigin.y) / tileSize).toInt() - overscan)
        val maxTileY = min(tileCountY(sourceZoom) - 1, floor((size.height - mapOrigin.y) / tileSize).toInt() + overscan)
        if (minTileX > maxTileX || minTileY > maxTileY) return emptyList()

        val keys = ArrayList<TileKey>((maxTileX - minTileX + 1) * (maxTileY - minTileY + 1))
        for (y in minTileY..maxTileY) {
            for (x in minTileX..maxTileX) keys += TileKey(sourceZoom, x, y)
        }
        return keys
    }

    fun screenRect(key: TileKey, size: Size): Rect {
        val tileScale = 2.0.pow(zoom - key.z)
        val tileSize = 256 * tileScale
        val mapOrigin = screenPoint(WorldPoint(MIN_X, MAX_Y), size)
        return Rect(
            left = (mapOrigin.x + key.x * tileSize).toFloat(),
            top = (mapOrigin.y + key.y * tileSize).toFloat(),
            right = (mapOrigin.x + (key.x + 1) * tileSize).toFloat(),
            bottom = (mapOrigin.y + (key.y + 1) * tileSize).toFloat(),
        )
    }

    companion object {
        const val PROJECTION = 0.01552
        const val MIN_LAYER_ZOOM = 2
        const val MAX_LAYER_ZOOM = 7
        const val MAX_ZOOM = 7.2

        val MAP_WIDTH_WORLD = 176 / PROJECTION
        val MAP_HEIGHT_WORLD = 144 / PROJECTION
        val MIN_X = (0 - 111.29) / PROJECTION
        val MAX_X = (176 - 111.29) / PROJECTION
        val MIN_Y = (63.6 - 144) / PROJECTION
        val MAX_Y = 63.6 / PROJECTION

        fun fitZoom(size: Size, padding: Float = 24f): Double {
            val width = max(120f, size.width - padding * 2)
            val height = max(120f, size.height - padding * 2)
            val scale = min(width / MAP_WIDTH_WORLD, height / MAP_HEIGHT_WORLD)
            return max(0.65, log2(scale / PROJECTION))
        }

        fun tileCountX(z: Int): Int = ceil(176 * 2.0.pow(z) / 256).toInt()
        fun tileCountY(z: Int): Int = ceil(144 * 2.0.pow(z) / 256).toInt()
    }
}

data class TileKey(val z: Int, val x: Int, val y: Int) {
    val url: String get() = "https://s.rsg.sc/sc/images/games/RDR2/map/game/$z/$x/$y.jpg"
    val relativePath: String get() = "$z/$x/$y.jpg"
}
