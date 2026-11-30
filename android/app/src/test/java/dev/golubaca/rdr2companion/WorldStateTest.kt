package dev.golubaca.rdr2companion

import dev.golubaca.rdr2companion.data.WorldState
import dev.golubaca.rdr2companion.data.objectItems
import dev.golubaca.rdr2companion.data.pedItems
import kotlinx.serialization.json.Json
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class WorldStateTest {
    private val json = Json {
        ignoreUnknownKeys = true
        isLenient = true
        explicitNulls = false
        coerceInputValues = true
    }

    @Test
    fun decodesThePausedFrame() {
        // GameRepository relies on this decoding, so it can show the Red Dead Online notice.
        val frame = json.decodeFromString<WorldState>("""{"type":"paused","reason":"online","version":"1.1.0","protocol":1}""")
        assertEquals("paused", frame.type)
        assertEquals("1.1.0", frame.version)
        assertEquals(1, frame.protocol)
    }

    @Test
    fun decodesTheDocumentedStateFrame() {
        val text = """
            {
              "type": "state",
              "player": {
                "x": -297.4, "y": 791.2, "z": 118.3, "heading": 87.5,
                "health": 150, "healthMax": 150, "stamina": 80.0, "staminaMax": 100.0,
                "healthCore": 100, "staminaCore": 72,
                "deadEye": 40.0, "deadEyeMax": 100.0, "deadEyeCore": 55,
                "dead": false, "bounty": 0, "wantedLevel": 0
              },
              "horse": null,
              "cash": 12345,
              "time": { "hour": 14, "minute": 30, "weekday": 3, "day": 12, "month": 5, "year": 1899 },
              "weather": { "current": "SUNNY", "next": "CLOUDS", "blend": 0.25 },
              "onMission": false,
              "waypoint": { "x": -300.0, "y": 800.0 },
              "challenges": { "sharpshooter": { "rank": 3, "max": 10 } },
              "stats": { "KILLS": 55, "DIST|MOUNT": 10448, "UNKNOWN": null },
              "compendium": { "animals": 1, "fish": 0, "herbs": 2, "horses": 1, "gangs": 1 },
              "nearby": {
                "peds": [[3846669566, -280.5, 801.2, false, 2]],
                "objects": [["s_pickup_goldbar01x", -305.0, 805.3]]
              }
            }
        """.trimIndent()

        val state = json.decodeFromString<WorldState>(text)
        assertEquals("state", state.type)
        assertEquals(-297.4, state.player.x, 0.0001)
        assertEquals(12345.0, state.cash)
        assertEquals(14, state.time?.hour)
        assertEquals("SUNNY", state.weather?.current)
        assertEquals(-300.0, state.waypoint?.x)
        assertEquals(3, state.challenges?.get("sharpshooter")?.rank)
        assertEquals(55.0, state.stat("KILLS"))
        assertEquals(10448.0, state.stat("DIST|MOUNT"))
        assertNull(state.stat("UNKNOWN"))
        assertEquals(1, state.compendium?.get("animals"))
        assertEquals(1, state.nearby?.pedItems()?.size)
        assertEquals(3846669566L, state.nearby?.pedItems()?.first()?.hash)
        assertEquals(2, state.nearby?.pedItems()?.first()?.quality)
        assertEquals("s_pickup_goldbar01x", state.nearby?.objectItems()?.first()?.model)
    }

    @Test
    fun toleratesMissingOptionalFields() {
        val state = json.decodeFromString<WorldState>("""{"player":{"x":1,"y":2}}""")
        assertNull(state.type)
        assertNull(state.protocol) // plugins before 1.1.0; GameRepository treats this as protocol 1
        assertEquals(1.0, state.player.x, 0.0001)
        assertNull(state.horse)
        assertNull(state.cash)
        assertNull(state.stats)
        assertNull(state.nearby)
        assertTrue(state.stats.orEmpty().isEmpty())
    }
}
