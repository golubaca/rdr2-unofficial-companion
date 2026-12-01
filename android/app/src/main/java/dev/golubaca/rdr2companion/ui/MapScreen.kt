package dev.golubaca.rdr2companion.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.detectTransformGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Layers
import androidx.compose.material.icons.filled.MyLocation
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.filled.Visibility
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.FilterQuality
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextMeasurer
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import dev.golubaca.rdr2companion.AppContainer
import dev.golubaca.rdr2companion.data.Fmt
import dev.golubaca.rdr2companion.data.LiveKind
import dev.golubaca.rdr2companion.data.MapCategory
import dev.golubaca.rdr2companion.data.NearbyItem
import dev.golubaca.rdr2companion.data.Status
import dev.golubaca.rdr2companion.data.WorldPoint
import dev.golubaca.rdr2companion.map.MapCamera
import dev.golubaca.rdr2companion.map.MapMarker
import dev.golubaca.rdr2companion.map.MapMarkerFactory
import dev.golubaca.rdr2companion.map.TileStore
import dev.golubaca.rdr2companion.map.hitDistance
import kotlin.math.hypot
import kotlin.math.log2
import kotlin.math.roundToInt

private enum class MapSheet {
    LAYERS, PLACES, NEARBY, SETTINGS, SPECIES
}

@Composable
fun MapScreen(container: AppContainer, modifier: Modifier = Modifier) {
    val game = container.game
    val tiles = container.tiles
    val status by game.status.collectAsStateWithLifecycle()
    val state by game.state.collectAsStateWithLifecycle()
    val nearby by game.nearby.collectAsStateWithLifecycle()
    val layers by game.layers.collectAsStateWithLifecycle()
    val speciesFilter by game.speciesFilter.collectAsStateWithLifecycle()
    val waypoint by game.companionWaypoint.collectAsStateWithLifecycle()
    val waypointLabel by game.companionWaypointLabel.collectAsStateWithLifecycle()
    val trail by game.trail.collectAsStateWithLifecycle()
    val trailDistance by game.trailDistanceMeters.collectAsStateWithLifecycle()
    val showTrail by game.showTrail.collectAsStateWithLifecycle()

    var mapSize by remember { mutableStateOf(IntSize.Zero) }
    var camera by remember { mutableStateOf(MapCamera(WorldPoint.valentine, 5.5)) }
    var follow by remember { mutableStateOf(true) }
    var didCenter by remember { mutableStateOf(false) }
    var selected by remember { mutableStateOf<MapMarker?>(null) }
    var sheet by remember { mutableStateOf<MapSheet?>(null) }
    var toast by remember { mutableStateOf<String?>(null) }
    val mapSizePx = Size(mapSize.width.toFloat(), mapSize.height.toFloat())

    val markers = remember(camera, mapSize, state, nearby, layers, speciesFilter, game.staticData.categories) {
        if (mapSize == IntSize.Zero) emptyList()
        else MapMarkerFactory.markers(game, camera, mapSizePx)
    }

    val player = state?.player
    val playerPoint = player?.point
    val latestMarkers by rememberUpdatedState(markers)
    val latestCamera by rememberUpdatedState(camera)
    val latestPlayer by rememberUpdatedState(playerPoint)

    LaunchedEffect(Unit) {
        kotlinx.coroutines.delay(3_000)
        tiles.prefetchOverview()
    }
    LaunchedEffect(camera, mapSize) {
        if (mapSize == IntSize.Zero) return@LaunchedEffect
        kotlinx.coroutines.delay(110)
        tiles.request(camera.tileKeys(mapSizePx))
    }
    LaunchedEffect(playerPoint, mapSize) {
        if (mapSize == IntSize.Zero || playerPoint == null) return@LaunchedEffect
        if (!didCenter) {
            didCenter = true
            follow = true
            camera = camera.centered(playerPoint, 5.7, mapSizePx)
        }
    }
    LaunchedEffect(playerPoint) {
        if (follow && playerPoint != null && mapSize != IntSize.Zero) {
            camera = camera.centered(playerPoint, camera.zoom, mapSizePx)
        }
    }
    LaunchedEffect(toast) {
        if (toast != null) {
            kotlinx.coroutines.delay(2_200)
            toast = null
        }
    }

    Box(
        modifier = modifier
            .fillMaxSize()
            .background(Rd.InkDeep)
            .onSizeChanged { mapSize = it },
    ) {
        MapCanvas(
            game = game,
            tiles = tiles,
            camera = camera,
            size = mapSizePx,
            markers = markers,
            selectedId = selected?.id,
            modifier = Modifier
                .fillMaxSize()
                .pointerInput(mapSize) {
                    detectTapGestures(
                        onTap = { location ->
                            handleMapTap(location, latestMarkers, latestCamera, mapSizePx, latestPlayer, game) { hit ->
                                if (hit != null) selected = hit
                            }
                        },
                        onDoubleTap = { location ->
                            follow = false
                            camera = latestCamera.zoomed(latestCamera.zoom + 1, location, mapSizePx)
                        },
                    )
                }
                .pointerInput(mapSize) {
                    detectTransformGestures { centroid, pan, zoom, _ ->
                        follow = false
                        selected = null
                        val current = latestCamera
                        val targetZoom = current.zoom + log2(zoom.coerceAtLeast(0.05f))
                        camera = current.panned(pan).zoomed(targetZoom, centroid, mapSizePx)
                    }
                },
        )

        MapHud(
            game = game,
            status = status,
            state = state,
            waypoint = waypoint,
            waypointLabel = waypointLabel,
            speciesFilter = speciesFilter,
            nearbyCount = nearby.count { game.isLiveVisible(it) },
            onSettings = { sheet = MapSheet.SETTINGS },
            onLayers = { sheet = MapSheet.LAYERS },
            onPlaces = { sheet = MapSheet.PLACES },
            onNearby = { sheet = MapSheet.NEARBY },
            onSpecies = { sheet = MapSheet.SPECIES },
            onRecenter = {
                follow = true
                camera = camera.centered(playerPoint ?: WorldPoint.valentine, maxOf(camera.zoom, 5.5), mapSizePx)
            },
            onClearWaypoint = { game.clearWaypoint() },
            showRecenter = !follow,
            trailPoints = trail.sumOf { it.size },
            trailDistance = trailDistance,
            showTrail = showTrail,
        )

        selected?.let { marker ->
            MarkerCallout(
                marker = marker,
                playerPoint = playerPoint,
                onSetWaypoint = {
                    game.setWaypoint(marker.point, marker.title)
                    toast = "Waypoint · ${marker.title}"
                    selected = null
                },
                onFly = {
                    follow = false
                    camera = camera.centered(marker.point, maxOf(camera.zoom, 6.3), mapSizePx)
                    selected = null
                },
                onClose = { selected = null },
                modifier = Modifier
                    .align(Alignment.BottomCenter)
                    .padding(horizontal = 14.dp, vertical = 150.dp),
            )
        }

        toast?.let { text ->
            Row(
                modifier = Modifier
                    .align(Alignment.TopCenter)
                    .padding(top = 88.dp)
                    .clip(RoundedCornerShape(20.dp))
                    .background(Rd.Ink.copy(alpha = 0.92f))
                    .padding(horizontal = 14.dp, vertical = 9.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(7.dp),
            ) {
                Icon(Icons.Filled.Star, contentDescription = null, tint = Rd.Gold, modifier = Modifier.size(13.dp))
                Text(text, style = MaterialTheme.typography.bodySmall, color = Rd.Parchment)
            }
        }

        sheet?.let { current ->
            when (current) {
                MapSheet.SETTINGS -> SettingsSheet(container) { sheet = null }
                MapSheet.LAYERS -> MapLayersSheet(
                    container = container,
                    onSpecies = { sheet = MapSheet.SPECIES },
                    onDismiss = { sheet = null },
                )
                MapSheet.PLACES -> MapPlacesSheet(
                    container = container,
                    onFly = { point, label ->
                        follow = false
                        camera = camera.centered(point, maxOf(camera.zoom, 6.3), mapSizePx)
                        toast = "Flying to $label"
                        sheet = null
                    },
                    onWaypoint = { point, label ->
                        game.setWaypoint(point, label)
                        toast = "Waypoint · $label"
                        sheet = null
                    },
                    onDismiss = { sheet = null },
                )
                MapSheet.NEARBY -> MapNearbySheet(
                    container = container,
                    onFly = { point, label ->
                        follow = false
                        camera = camera.centered(point, maxOf(camera.zoom, 6.3), mapSizePx)
                        toast = "Flying to $label"
                        sheet = null
                    },
                    onWaypoint = { point, label ->
                        game.setWaypoint(point, label)
                        toast = "Waypoint · $label"
                        sheet = null
                    },
                    onDismiss = { sheet = null },
                )
                MapSheet.SPECIES -> SpeciesFilterSheet(container) { sheet = null }
            }
        }
    }
}

private fun handleMapTap(
    location: Offset,
    markers: List<MapMarker>,
    camera: MapCamera,
    size: Size,
    playerPoint: WorldPoint?,
    game: dev.golubaca.rdr2companion.data.GameRepository,
    onSelection: (MapMarker?) -> Unit,
) {
    if (playerPoint != null) {
        val playerScreen = camera.screenPoint(playerPoint, size)
        if (hypot(playerScreen.x - location.x, playerScreen.y - location.y) <= 30) {
            onSelection(null)
            return
        }
    }
    val hit = markers
        .map { it to it.hitDistance(location) }
        .filter { it.second <= 23f }
        .minByOrNull { it.second }
        ?.first
    if (hit != null) {
        onSelection(hit)
        return
    }
    val world = camera.worldPoint(location, size)
    game.setWaypoint(world)
}

@Composable
private fun MapCanvas(
    game: dev.golubaca.rdr2companion.data.GameRepository,
    tiles: TileStore,
    camera: MapCamera,
    size: Size,
    markers: List<MapMarker>,
    selectedId: String?,
    modifier: Modifier = Modifier,
) {
    val revision by tiles.revision.collectAsStateWithLifecycle()
    val state by game.state.collectAsStateWithLifecycle()
    val trail by game.trail.collectAsStateWithLifecycle()
    val showTrail by game.showTrail.collectAsStateWithLifecycle()
    val waypoint by game.companionWaypoint.collectAsStateWithLifecycle()
    val gameWaypoint = state?.waypoint
    val player = state?.player
    val horse = state?.horse
    val textMeasurer = rememberTextMeasurer()
    val glyphLayouts = remember(markers, textMeasurer) {
        markers.map { it.glyph }.distinct().associateWith { glyph ->
            textMeasurer.measure(AnnotatedString(glyph), style = TextStyle(fontSize = 10.sp))
        }
    }

    Canvas(modifier) {
        if (revision < 0) return@Canvas
        drawRect(Rd.InkDeep)
        if (size.width <= 1f || size.height <= 1f) return@Canvas

        val mapRect = mapRect(camera, size)
        clipRect(mapRect.left, mapRect.top, mapRect.right, mapRect.bottom) {
            drawTiles(this, tiles, camera, size)
        }
        drawRect(
            color = Rd.Gold.copy(alpha = 0.22f),
            topLeft = mapRect.topLeft,
            size = mapRect.size,
            style = Stroke(1.dp.toPx()),
        )

        if (showTrail && trail.isNotEmpty()) drawTrail(trail, camera, size)
        waypoint?.let { target ->
            if (player != null) {
                drawRoute(camera.screenPoint(player.point, size), camera.screenPoint(target, size))
            }
        }

        for (marker in markers) {
            drawMarker(marker, selectedId == marker.id, glyphLayouts[marker.glyph])
        }

        if (horse != null && horse.riding != true) {
            val p = camera.screenPoint(horse.point, size)
            drawCircle(Rd.Ink, radius = 8.dp.toPx(), center = p)
            drawCircle(Rd.Copper, radius = 8.dp.toPx(), center = p, style = Stroke(1.dp.toPx()))
            drawCircle(Rd.Copper, radius = 3.dp.toPx(), center = p)
        }

        gameWaypoint?.let { drawPin(camera.screenPoint(it, size), Rd.Blue, false) }
        waypoint?.let { drawPin(camera.screenPoint(it, size), Rd.Red, true) }

        if (player != null) {
            drawPlayer(camera.screenPoint(player.point, size), player.heading, player.dead)
        }
    }
}

private fun mapRect(camera: MapCamera, size: Size): Rect {
    val origin = camera.screenPoint(WorldPoint(MapCamera.MIN_X, MapCamera.MAX_Y), size)
    val scale = camera.pointsPerWorldUnit
    return Rect(
        left = origin.x,
        top = origin.y,
        right = (origin.x + MapCamera.MAP_WIDTH_WORLD * scale).toFloat(),
        bottom = (origin.y + MapCamera.MAP_HEIGHT_WORLD * scale).toFloat(),
    )
}

private fun drawTiles(scope: DrawScope, tiles: TileStore, camera: MapCamera, size: Size) {
    for (key in camera.tileKeys(size, overscan = 1)) {
        val rect = camera.screenRect(key, size)
        val image = tiles.image(key)
        if (image != null) {
            scope.drawImage(
                image = image.asImageBitmap(),
                srcOffset = IntOffset.Zero,
                srcSize = IntSize(image.width, image.height),
                dstOffset = IntOffset(rect.left.roundToInt(), rect.top.roundToInt()),
                dstSize = IntSize(rect.width.roundToInt(), rect.height.roundToInt()),
                filterQuality = FilterQuality.Low,
            )
        } else {
            val ancestor = tiles.ancestor(key) ?: continue
            val ancestorRect = camera.screenRect(ancestor.first, size)
            scope.clipRect(rect.left, rect.top, rect.right, rect.bottom) {
                drawImage(
                    image = ancestor.second.asImageBitmap(),
                    srcOffset = IntOffset.Zero,
                    srcSize = IntSize(ancestor.second.width, ancestor.second.height),
                    dstOffset = IntOffset(ancestorRect.left.roundToInt(), ancestorRect.top.roundToInt()),
                    dstSize = IntSize(ancestorRect.width.roundToInt(), ancestorRect.height.roundToInt()),
                    filterQuality = FilterQuality.Low,
                )
            }
        }
    }
}

private fun DrawScope.drawTrail(trail: List<List<WorldPoint>>, camera: MapCamera, size: Size) {
    val path = Path()
    for (segment in trail) {
        if (segment.isEmpty()) continue
        val first = camera.screenPoint(segment.first(), size)
        path.moveTo(first.x, first.y)
        for (point in segment.drop(1)) {
            val next = camera.screenPoint(point, size)
            path.lineTo(next.x, next.y)
        }
    }
    drawPath(
        path = path,
        color = Rd.Gold.copy(alpha = 0.78f),
        style = Stroke(3.dp.toPx(), cap = StrokeCap.Round, join = StrokeJoin.Round),
    )
}

private fun DrawScope.drawRoute(from: Offset, to: Offset) {
    drawLine(
        color = Rd.Gold.copy(alpha = 0.9f),
        start = from,
        end = to,
        strokeWidth = 2.dp.toPx(),
        cap = StrokeCap.Round,
        pathEffect = PathEffect.dashPathEffect(floatArrayOf(10.dp.toPx(), 8.dp.toPx())),
    )
}

private fun DrawScope.drawMarker(
    marker: MapMarker,
    selected: Boolean,
    glyphLayout: androidx.compose.ui.text.TextLayoutResult?,
) {
    val radius = if (selected) 14.dp.toPx() else 11.dp.toPx()
    if (selected) {
        drawCircle(marker.tint.copy(alpha = 0.20f), radius = radius + 8.dp.toPx(), center = marker.screen)
    }
    drawCircle(Rd.Ink.copy(alpha = if (marker.dead) 0.55f else 0.92f), radius = radius, center = marker.screen)
    drawCircle(
        color = marker.tint.copy(alpha = if (marker.dead) 0.45f else 0.9f),
        radius = radius,
        center = marker.screen,
        style = Stroke(if (selected) 2.dp.toPx() else 1.dp.toPx()),
    )
    if (marker.liveKind == LiveKind.PERFECT) {
        drawStar(marker.screen + Offset(radius * 0.7f, -radius * 0.7f), radius * 0.35f)
    } else if (glyphLayout != null) {
        drawText(
            textLayoutResult = glyphLayout,
            topLeft = marker.screen - Offset(glyphLayout.size.width / 2f, glyphLayout.size.height / 2f),
        )
    }
    if (marker.dead) {
        drawCircle(Rd.Ink.copy(alpha = 0.45f), radius = radius, center = marker.screen)
    }
}

private fun DrawScope.drawStar(center: Offset, radius: Float) {
    val path = Path()
    for (index in 0 until 10) {
        val r = if (index % 2 == 0) radius else radius * 0.45f
        val angle = index / 10.0 * Math.PI * 2 - Math.PI / 2
        val p = Offset(center.x + (kotlin.math.cos(angle) * r).toFloat(), center.y + (kotlin.math.sin(angle) * r).toFloat())
        if (index == 0) path.moveTo(p.x, p.y) else path.lineTo(p.x, p.y)
    }
    path.close()
    drawPath(path, Rd.Gold)
}

private fun DrawScope.drawPin(screen: Offset, color: Color, flag: Boolean) {
    drawCircle(color, radius = 8.dp.toPx(), center = screen)
    drawCircle(Rd.Parchment.copy(alpha = 0.9f), radius = 8.dp.toPx(), center = screen, style = Stroke(1.2.dp.toPx()))
    if (flag) {
        drawLine(Rd.Parchment, screen + Offset(0f, -10.dp.toPx()), screen + Offset(0f, 2.dp.toPx()), 1.5.dp.toPx())
        drawRect(Rd.Parchment, topLeft = screen + Offset(0f, -10.dp.toPx()), size = Size(6.dp.toPx(), 4.dp.toPx()))
    }
}

private fun DrawScope.drawPlayer(screen: Offset, heading: Double, dead: Boolean) {
    drawCircle(Rd.Gold.copy(alpha = 0.12f), radius = 23.dp.toPx(), center = screen)
    drawCircle(Rd.Gold.copy(alpha = 0.35f), radius = 17.dp.toPx(), center = screen, style = Stroke(1.dp.toPx()))
    rotate(degrees = -heading.toFloat(), pivot = screen) {
        val path = Path().apply {
            moveTo(screen.x, screen.y - 11.dp.toPx())
            lineTo(screen.x - 7.dp.toPx(), screen.y + 7.dp.toPx())
            lineTo(screen.x, screen.y + 3.dp.toPx())
            lineTo(screen.x + 7.dp.toPx(), screen.y + 7.dp.toPx())
            close()
        }
        drawPath(path, if (dead) Rd.Dim else Rd.Parchment)
    }
}

@Composable
private fun MapHud(
    game: dev.golubaca.rdr2companion.data.GameRepository,
    status: Status,
    state: dev.golubaca.rdr2companion.data.WorldState?,
    waypoint: WorldPoint?,
    waypointLabel: String?,
    speciesFilter: Set<String>,
    nearbyCount: Int,
    onSettings: () -> Unit,
    onLayers: () -> Unit,
    onPlaces: () -> Unit,
    onNearby: () -> Unit,
    onSpecies: () -> Unit,
    onRecenter: () -> Unit,
    onClearWaypoint: () -> Unit,
    showRecenter: Boolean,
    trailPoints: Int,
    trailDistance: Double,
    showTrail: Boolean,
) {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(horizontal = 12.dp, vertical = 8.dp),
    ) {
        Row(verticalAlignment = Alignment.Top) {
            Column(verticalArrangement = Arrangement.spacedBy(7.dp)) {
                ConnectionPill(status, game.statusDetail(), onSettings)
                WorldChip(state)
            }
            Spacer(Modifier.weight(1f))
            Column(verticalArrangement = Arrangement.spacedBy(12.dp), horizontalAlignment = Alignment.End) {
                MapRoundButton(Icons.Filled.Search, "Search places", onPlaces)
                MapRoundButton(Icons.Filled.Layers, "Map layers", onLayers)
                MapRoundButton(Icons.Filled.Visibility, "Nearby ($nearbyCount)", onNearby, badge = nearbyCount.takeIf { it > 0 })
            }
        }
        Spacer(Modifier.weight(1f))
        Column(verticalArrangement = Arrangement.spacedBy(7.dp)) {
            if (speciesFilter.isNotEmpty()) {
                Row(
                    modifier = Modifier
                        .clip(CircleShape)
                        .background(Rd.Ink.copy(alpha = 0.9f))
                        .clickable(onClick = onSpecies)
                        .padding(horizontal = 12.dp, vertical = 7.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Icon(Icons.Filled.Visibility, contentDescription = null, tint = Rd.Gold, modifier = Modifier.size(13.dp))
                    Text(game.speciesFilterSummary(), style = MaterialTheme.typography.labelSmall, color = Rd.Parchment)
                    Text("·", color = Rd.Dim)
                    Text("clear", style = MaterialTheme.typography.labelSmall, color = Rd.Gold, modifier = Modifier.clickable { game.clearSpeciesFilter() })
                }
            }
            if (waypoint != null) {
                Row(
                    modifier = Modifier
                        .clip(CircleShape)
                        .background(Rd.Ink.copy(alpha = 0.92f))
                        .padding(horizontal = 12.dp, vertical = 7.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Text("⚑", color = Rd.Red)
                    Text(
                        text = waypointLabel ?: "Companion waypoint",
                        style = MaterialTheme.typography.labelSmall,
                        color = Rd.Parchment,
                    )
                    val distance = game.waypointDistance()
                    val bearing = game.waypointBearing()
                    if (distance != null && bearing != null) {
                        Text("${Fmt.distance(distance)} ${Fmt.bearing(bearing)}", style = MaterialTheme.typography.labelSmall, color = Rd.Gold)
                    }
                    IconButton(onClick = onClearWaypoint, modifier = Modifier.size(22.dp)) {
                        Icon(Icons.Filled.Close, contentDescription = "Clear waypoint", tint = Rd.Dim, modifier = Modifier.size(13.dp))
                    }
                }
            }
            VitalsStrip(game)
            Row(verticalAlignment = Alignment.Bottom) {
                Text(
                    text = if (showTrail) "$trailPoints pts · ${Fmt.distance(trailDistance)}" else "Trail off",
                    style = MaterialTheme.typography.labelSmall,
                    color = Rd.Parchment.copy(alpha = 0.55f),
                )
                Spacer(Modifier.weight(1f))
                Text("MAP © ROCKSTAR GAMES", style = MaterialTheme.typography.labelSmall, color = Rd.Parchment.copy(alpha = 0.42f))
            }
        }
    }
    if (showRecenter) {
        Box(Modifier.fillMaxSize().padding(bottom = 155.dp, end = 14.dp), contentAlignment = Alignment.BottomEnd) {
            MapRoundButton(Icons.Filled.MyLocation, "Recenter", onRecenter)
        }
    }
}

@Composable
private fun ConnectionPill(status: Status, detail: String, onClick: () -> Unit) {
    Row(
        modifier = Modifier
            .clip(CircleShape)
            .background(Rd.Ink.copy(alpha = 0.92f))
            .clickable(onClick = onClick)
            .padding(horizontal = 10.dp, vertical = 7.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        val color = when (status) {
            Status.LIVE -> Rd.Green
            Status.CONNECTING, Status.WAITING, Status.PAUSED -> Rd.Gold
            Status.LOST -> Rd.Red
            Status.IDLE -> Rd.Dim
        }
        Box(Modifier.size(6.dp).background(color, CircleShape))
        Text(status.label, style = MaterialTheme.typography.labelSmall, color = Rd.Parchment)
        Icon(Icons.Filled.Settings, contentDescription = "Connection settings", tint = Rd.Dim, modifier = Modifier.size(12.dp))
    }
}

@Composable
private fun WorldChip(state: dev.golubaca.rdr2companion.data.WorldState?) {
    Row(
        modifier = Modifier
            .clip(CircleShape)
            .background(Rd.Ink.copy(alpha = 0.82f))
            .padding(horizontal = 10.dp, vertical = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(7.dp),
    ) {
        Text(
            text = state?.time?.let { Fmt.clock(it.hour, it.minute) } ?: "--:--",
            style = MaterialTheme.typography.bodySmall,
            color = Rd.Parchment,
        )
        Text("·", color = Rd.Dim)
        Text(
            text = state?.weather?.let { Fmt.weather(it.current) } ?: "—",
            style = MaterialTheme.typography.labelSmall,
            color = Rd.Gold,
        )
        if (state?.onMission == true) Pill("MISSION", Rd.Gold)
    }
}

@Composable
private fun MapRoundButton(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    description: String,
    onClick: () -> Unit,
    badge: Int? = null,
) {
    Box {
        IconButton(
            onClick = onClick,
            modifier = Modifier
                .size(44.dp)
                .clip(CircleShape)
                .background(Rd.Ink.copy(alpha = 0.9f)),
        ) {
            Icon(icon, contentDescription = description, tint = Rd.Parchment, modifier = Modifier.size(18.dp))
        }
        if (badge != null) {
            Box(
                modifier = Modifier
                    .align(Alignment.TopEnd)
                    .size(16.dp)
                    .clip(CircleShape)
                    .background(Rd.Red),
                contentAlignment = Alignment.Center,
            ) {
                Text(badge.toString(), style = MaterialTheme.typography.labelSmall.copy(fontSize = 8.sp), color = Rd.Parchment)
            }
        }
    }
}

@Composable
private fun VitalsStrip(game: dev.golubaca.rdr2companion.data.GameRepository) {
    val state by game.state.collectAsStateWithLifecycle()
    val player = state?.player
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(18.dp))
            .background(Rd.Ink.copy(alpha = 0.92f))
            .padding(horizontal = 11.dp, vertical = 9.dp),
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        VitalMini("Health", player?.health, player?.healthMax, player?.healthCore, Rd.Red)
        VitalMini("Stamina", player?.stamina, player?.staminaMax, player?.staminaCore, Rd.Green)
        VitalMini("Dead Eye", player?.deadEye, player?.deadEyeMax, player?.deadEyeCore, Rd.Gold)
    }
}

@Composable
private fun RowScope.VitalMini(title: String, value: Double?, max: Double?, core: Double?, tint: Color) {
    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(title.uppercase(), style = MaterialTheme.typography.labelSmall.copy(fontSize = 7.sp), color = Rd.Dim)
            Spacer(Modifier.weight(1f))
            Text(if (value != null) value.toInt().toString() else "—", style = MaterialTheme.typography.labelSmall, color = Rd.ParchmentDim)
        }
        ProgressBar(if (value != null && max != null) Fmt.percent(value, max) else 0.0, color = tint, height = 4)
        if (core != null) {
            ProgressBar((core / 100.0).coerceIn(0.0, 1.0), color = tint.copy(alpha = 0.55f), height = 2)
        }
    }
}

@Composable
private fun MarkerCallout(
    marker: MapMarker,
    playerPoint: WorldPoint?,
    onSetWaypoint: () -> Unit,
    onFly: () -> Unit,
    onClose: () -> Unit,
    modifier: Modifier = Modifier,
) {
    Column(
        modifier = modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(18.dp))
            .background(Rd.Ink.copy(alpha = 0.96f))
            .padding(14.dp),
        verticalArrangement = Arrangement.spacedBy(7.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(marker.title, style = MaterialTheme.typography.titleMedium, color = Rd.Parchment, modifier = Modifier.weight(1f))
            IconButton(onClick = onClose) {
                Icon(Icons.Filled.Close, contentDescription = "Close", tint = Rd.Dim)
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            marker.subtitle?.let { Text(it, style = MaterialTheme.typography.bodySmall, color = Rd.Dim) }
            marker.stars?.let { Text(it, style = MaterialTheme.typography.bodySmall, color = Rd.Gold) }
            if (playerPoint != null) {
                Text(
                    text = "${Fmt.distance(marker.point.distanceTo(playerPoint))} ${Fmt.bearing(playerPoint.bearingTo(marker.point))}",
                    style = MaterialTheme.typography.labelSmall,
                    color = Rd.Gold,
                )
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            TextButton(onClick = onSetWaypoint) { Text("Set waypoint", color = Rd.Gold) }
            TextButton(onClick = onFly) { Text("Fly here", color = Rd.ParchmentDim) }
        }
    }
}
