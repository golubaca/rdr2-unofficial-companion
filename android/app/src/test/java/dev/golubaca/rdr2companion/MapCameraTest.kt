package dev.golubaca.rdr2companion

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import dev.golubaca.rdr2companion.data.WorldPoint
import dev.golubaca.rdr2companion.map.MapCamera
import org.junit.Assert.assertEquals
import org.junit.Test

class MapCameraTest {
    private val size = Size(1000f, 800f)

    @Test
    fun centerMapsToScreenCenter() {
        val camera = MapCamera(WorldPoint(-300.0, 800.0), 5.0)
        val screen = camera.screenPoint(camera.center, size)
        assertEquals(size.width / 2f, screen.x, 0.001f)
        assertEquals(size.height / 2f, screen.y, 0.001f)
    }

    @Test
    fun worldToScreenIsInvertible() {
        val camera = MapCamera(WorldPoint(-300.0, 800.0), 5.0)
        val point = WorldPoint(-250.0, 760.0)
        val screen = camera.screenPoint(point, size)
        val world = camera.worldPoint(screen, size)
        assertEquals(point.x, world.x, 0.0001)
        assertEquals(point.y, world.y, 0.0001)
    }

    @Test
    fun projectionMatchesTheSharedFormula() {
        val camera = MapCamera(WorldPoint(0.0, 0.0), 0.0)
        val screen = camera.screenPoint(WorldPoint(100.0, 0.0), size)
        assertEquals(size.width / 2f + 0.01552f * 100f, screen.x, 0.001f)
        assertEquals(size.height / 2f, screen.y, 0.001f)
    }

    @Test
    fun tileCountsGrowWithZoom() {
        assertEquals(3, MapCamera.tileCountX(2))
        assertEquals(3, MapCamera.tileCountY(2))
        assertEquals(6, MapCamera.tileCountX(3))
        assertEquals(5, MapCamera.tileCountY(3))
    }

    @Test
    fun pannedCameraMovesTheWorldUnderTheFinger() {
        val camera = MapCamera(WorldPoint(0.0, 0.0), 5.0)
        val panned = camera.panned(Offset(100f, 0f))
        assertEquals(-100.0 / camera.pointsPerWorldUnit, panned.center.x, 0.0001)
    }
}
