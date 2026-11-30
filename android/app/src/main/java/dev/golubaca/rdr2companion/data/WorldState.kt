package dev.golubaca.rdr2companion.data

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.doubleOrNull
import kotlinx.serialization.json.intOrNull
import kotlinx.serialization.json.longOrNull
import kotlin.math.atan2
import kotlin.math.hypot

@Serializable
data class WorldPoint(
    val x: Double = 0.0,
    val y: Double = 0.0,
) {
    fun distanceTo(other: WorldPoint): Double = hypot(other.x - x, other.y - y)

    /** Compass bearing in degrees, 0 = north, clockwise. */
    fun bearingTo(other: WorldPoint): Double {
        var degrees = atan2(other.x - x, other.y - y) * 180 / Math.PI
        if (degrees < 0) degrees += 360.0
        return degrees
    }

    companion object {
        val mapCenter = WorldPoint(-1500.0, -540.0)
        val valentine = WorldPoint(-369.0, 788.0)
    }
}

@Serializable
data class Ped(
    val x: Double = 0.0,
    val y: Double = 0.0,
    val z: Double = 0.0,
    val heading: Double = 0.0,
    val health: Double = 0.0,
    val healthMax: Double = 0.0,
    val stamina: Double = 0.0,
    val staminaMax: Double = 0.0,
    val healthCore: Double = 0.0,
    val staminaCore: Double = 0.0,
    val deadEye: Double? = null,
    val deadEyeMax: Double? = null,
    val deadEyeCore: Double? = null,
    val dead: Boolean = false,
    val bounty: Double? = null,
    val wantedLevel: Double? = null,
    val riding: Boolean? = null,
) {
    val point: WorldPoint get() = WorldPoint(x, y)
}

@Serializable
data class GameClock(
    val hour: Int = 0,
    val minute: Int = 0,
    val weekday: Int = 0,
    val day: Int = 1,
    val month: Int = 1,
    val year: Int = 1899,
)

@Serializable
data class Weather(
    val current: String = "",
    val next: String = "",
    val blend: Double = 0.0,
) {
    val isTransitioning: Boolean get() = current.isNotEmpty() && next.isNotEmpty() && current != next
}

@Serializable
data class Challenge(
    val rank: Int = 0,
    val max: Int = 10,
)

@Serializable
data class Nearby(
    val peds: List<JsonArray> = emptyList(),
    val objects: List<JsonArray> = emptyList(),
)

data class NearbyPed(
    val hash: Long,
    val x: Double,
    val y: Double,
    val dead: Boolean,
    val quality: Int,
) {
    val point: WorldPoint get() = WorldPoint(x, y)
}

data class NearbyObject(
    val model: String,
    val x: Double,
    val y: Double,
) {
    val point: WorldPoint get() = WorldPoint(x, y)
}

@Serializable
data class WorldState(
    val type: String? = null,
    /** Plugin version and protocol; plugins before 1.1.0 send neither (protocol 1). */
    val version: String? = null,
    val protocol: Int? = null,
    val player: Ped = Ped(),
    val horse: Ped? = null,
    val cash: Double? = null,
    val time: GameClock? = null,
    val weather: Weather? = null,
    val onMission: Boolean? = null,
    val waypoint: WorldPoint? = null,
    val challenges: Map<String, Challenge>? = null,
    val stats: Map<String, JsonElement>? = null,
    val compendium: Map<String, Int>? = null,
    val nearby: Nearby? = null,
) {
    fun stat(key: String): Double? = stats?.get(key).asDouble()

    val playerPoint: WorldPoint get() = player.point
    val isDead: Boolean get() = player.dead
    val wanted: Boolean get() = (player.wantedLevel ?: 0.0) > 0.0
}

private fun JsonElement?.asDouble(): Double? = (this as? JsonPrimitive)?.doubleOrNull

fun Nearby.pedItems(): List<NearbyPed> = peds.mapNotNull { row ->
    runCatching {
        NearbyPed(
            hash = row[0].asLong() ?: return@runCatching null,
            x = row[1].asDouble() ?: return@runCatching null,
            y = row[2].asDouble() ?: return@runCatching null,
            dead = row[3].asBool() ?: false,
            quality = row[4].asInt() ?: -1,
        )
    }.getOrNull()
}

fun Nearby.objectItems(): List<NearbyObject> = objects.mapNotNull { row ->
    runCatching {
        NearbyObject(
            model = row[0].asString() ?: return@runCatching null,
            x = row[1].asDouble() ?: return@runCatching null,
            y = row[2].asDouble() ?: return@runCatching null,
        )
    }.getOrNull()
}

private fun JsonElement?.asLong(): Long? = (this as? JsonPrimitive)?.longOrNull
private fun JsonElement?.asInt(): Int? = (this as? JsonPrimitive)?.intOrNull
private fun JsonElement?.asBool(): Boolean? = (this as? JsonPrimitive)?.booleanOrNull
private fun JsonElement?.asString(): String? = (this as? JsonPrimitive)?.contentOrNull
