package dev.golubaca.rdr2companion.data

import android.content.Context
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.add
import kotlinx.serialization.json.doubleOrNull
import kotlinx.serialization.json.buildJsonArray
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.Response
import okhttp3.WebSocket
import okhttp3.WebSocketListener
import java.util.concurrent.TimeUnit
import kotlin.math.ceil

data class NearbyItem(
    val id: String,
    val kind: LiveKind,
    val name: String,
    val point: WorldPoint,
    val dead: Boolean,
    val quality: Int,
    val model: String? = null,
)

enum class Phase { IDLE, CONNECTING, OPEN, OFFLINE }

enum class Status(val label: String) {
    IDLE("OFFLINE"),
    CONNECTING("CONNECTING"),
    LIVE("LIVE"),
    WAITING("WAITING"),
    LOST("LINK LOST"),
    PAUSED("ONLINE · PAUSED"),
}

class GameRepository(
    context: Context,
    val staticData: StaticData,
    private val preferences: Preferences,
) {
    private val json = Json {
        ignoreUnknownKeys = true
        isLenient = true
        explicitNulls = false
        coerceInputValues = true
    }

    private val client = OkHttpClient.Builder()
        .pingInterval(20, TimeUnit.SECONDS)
        .connectTimeout(10, TimeUnit.SECONDS)
        .readTimeout(0, TimeUnit.MILLISECONDS)
        .build()

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)

    private val _state = kotlinx.coroutines.flow.MutableStateFlow<WorldState?>(null)
    val state = _state

    private val _phase = kotlinx.coroutines.flow.MutableStateFlow(Phase.IDLE)
    val phase = _phase

    private val _status = kotlinx.coroutines.flow.MutableStateFlow(Status.IDLE)
    val status = _status

    private val _lastError = kotlinx.coroutines.flow.MutableStateFlow<String?>(null)
    val lastError = _lastError

    private val _lastStateAt = kotlinx.coroutines.flow.MutableStateFlow<Long?>(null)
    /** When the plugin last said it is paused (the player is in Red Dead Online). */
    @Volatile private var pausedAt: Long? = null
    private fun isPaused() = pausedAt?.let { System.currentTimeMillis() - it < 5_000 } == true
    private fun lastMessageAt(): Long? = listOfNotNull(_lastStateAt.value, pausedAt).maxOrNull()
    val lastStateAt = _lastStateAt

    private val _pluginVersion = kotlinx.coroutines.flow.MutableStateFlow<String?>(null)
    val pluginVersion = _pluginVersion
    @Volatile private var pluginProtocol: Int? = null

    private val _trail = kotlinx.coroutines.flow.MutableStateFlow<List<List<WorldPoint>>>(listOf(emptyList()))
    val trail = _trail

    private val _trailDistanceMeters = kotlinx.coroutines.flow.MutableStateFlow(0.0)
    val trailDistanceMeters = _trailDistanceMeters

    private val _nearby = kotlinx.coroutines.flow.MutableStateFlow<List<NearbyItem>>(emptyList())
    val nearby = _nearby

    private val _liveCounts = kotlinx.coroutines.flow.MutableStateFlow<Map<String, Int>>(emptyMap())
    val liveCounts = _liveCounts

    private val _compStats = kotlinx.coroutines.flow.MutableStateFlow<Map<String, Double>>(emptyMap())
    val compStats = _compStats

    private val _compSeenKeys = kotlinx.coroutines.flow.MutableStateFlow<Set<String>>(emptySet())
    val compSeenKeys = _compSeenKeys

    private val _companionWaypoint = kotlinx.coroutines.flow.MutableStateFlow<WorldPoint?>(null)
    val companionWaypoint = _companionWaypoint

    private val _companionWaypointLabel = kotlinx.coroutines.flow.MutableStateFlow<String?>(null)
    val companionWaypointLabel = _companionWaypointLabel

    private val _connectionLog = kotlinx.coroutines.flow.MutableStateFlow<List<String>>(emptyList())
    val connectionLog = _connectionLog

    private val _hasConnected = kotlinx.coroutines.flow.MutableStateFlow(false)
    val hasConnected = _hasConnected

    val host = preferences.host
    val autoConnect = preferences.autoConnect
    val recentHosts = preferences.recentHosts
    val layers = preferences.layers
    val showTrail = preferences.showTrail
    val haptics = preferences.haptics
    val keepAwake = preferences.keepAwake
    val speciesFilter = preferences.speciesFilter

    private val compendiumPages: Int get() = maxOf(1, ceil(staticData.compendiumPairs.size / MAX_COMPENDIUM_PAGE.toDouble()).toInt())

    @Volatile private var generation = 0
    @Volatile private var webSocket: WebSocket? = null
    @Volatile private var socketOpened = false
    @Volatile private var sessionReceivedState = false
    @Volatile private var resentWaypoint = false
    private var connectionJob: Job? = null
    private var watchJob: Job? = null
    private var compPage = 0
    private var didStart = false
    private var userStopped = false
    private var lastNearbySignature: List<NearbyItem> = emptyList()

    fun start() {
        if (didStart) return
        didStart = true
        startTicker()
        if (preferences.autoConnect.value && preferences.host.value.isNotEmpty() && connectionJob == null) {
            connect(preferences.host.value)
        }
    }

    fun connect(rawHost: String? = null) {
        if (rawHost != null) {
            val normalized = normalizeHost(rawHost)
            if (normalized.isEmpty()) {
                _lastError.value = "Enter the gaming PC's address first."
                return
            }
            if (normalized != preferences.host.value) {
                _compStats.value = emptyMap()
                _compSeenKeys.value = emptySet()
                compPage = 0
            }
            preferences.setHost(normalized)
        }
        val target = preferences.host.value
        if (target.isEmpty()) {
            _lastError.value = "Enter the gaming PC's address first."
            return
        }
        record("Connecting to ws://$target:$PORT")
        userStopped = false
        _lastError.value = null
        generation += 1
        val gen = generation
        connectionJob?.cancel()
        watchJob?.cancel()
        webSocket?.cancel()
        webSocket = null
        _phase.value = Phase.CONNECTING
        _status.value = Status.CONNECTING
        connectionJob = scope.launch { connectionLoop(gen) }
    }

    fun disconnect() {
        record("Disconnected by user")
        userStopped = true
        generation += 1
        connectionJob?.cancel()
        connectionJob = null
        watchJob?.cancel()
        watchJob = null
        webSocket?.close(1000, "Disconnected")
        webSocket = null
        _phase.value = Phase.IDLE
        _status.value = Status.IDLE
        _lastError.value = null
    }

    fun forgetHost() {
        disconnect()
        preferences.clearHost()
        _compStats.value = emptyMap()
        _compSeenKeys.value = emptySet()
        compPage = 0
    }

    fun appBecameActive() {
        if (!didStart) return
        val last = lastMessageAt()
        if (_hasConnected.value) {
            if (last == null || System.currentTimeMillis() - last > 8_000) {
                connect(preferences.host.value)
            }
        } else {
            ensureConnected()
        }
    }

    fun ensureConnected() {
        if (!preferences.autoConnect.value || preferences.host.value.isEmpty() || userStopped) return
        if (_phase.value == Phase.CONNECTING) return
        val last = lastMessageAt()
        if (_phase.value != Phase.OPEN || last == null || System.currentTimeMillis() - last > 25_000) {
            connect(preferences.host.value)
        }
    }

    private suspend fun connectionLoop(gen: Int) {
        var attempt = 0
        while (scope.isActive && gen == generation) {
            try {
                runSession(gen)
                if (gen != generation) break
                throw ClosedConnection()
            } catch (cancelled: kotlinx.coroutines.CancellationException) {
                throw cancelled
            } catch (error: Throwable) {
                if (gen != generation) break
                recordError(error)
                _lastError.value = friendly(error, preferences.host.value)
                record("Failed: ${_lastError.value}")
                _phase.value = Phase.OFFLINE
                _status.value = Status.LOST
            }
            attempt += 1
            if (userStopped || gen != generation) break
            delay(2_000)
        }
    }

    private suspend fun runSession(gen: Int) {
        val target = preferences.host.value
        val request = Request.Builder().url("ws://$target:$PORT").build()
        val closed = CompletableDeferred<Unit>()
        socketOpened = false
        sessionReceivedState = false
        resentWaypoint = false

        val listener = object : WebSocketListener() {
            override fun onOpen(webSocket: WebSocket, response: Response) {
                if (gen != generation) {
                    webSocket.close(1000, "Replaced")
                    return
                }
                socketOpened = true
                _phase.value = Phase.OPEN
                _status.value = Status.WAITING
                _lastError.value = null
                record("WebSocket open")
                startWatchLoop(gen)
                if (!resentWaypoint) {
                    _companionWaypoint.value?.let { point ->
                        resentWaypoint = true
                        sendWaypoint(point)
                    }
                }
            }

            override fun onMessage(webSocket: WebSocket, text: String) {
                if (gen == generation) handleMessage(text)
            }

            override fun onFailure(webSocket: WebSocket, t: Throwable, response: Response?) {
                if (gen == generation) {
                    recordError(t)
                    _lastError.value = friendly(t, preferences.host.value)
                }
                closed.complete(Unit)
            }

            override fun onClosed(webSocket: WebSocket, code: Int, reason: String) {
                closed.complete(Unit)
            }
        }

        val ws = client.newWebSocket(request, listener)
        webSocket = ws

        val watchdog = scope.launch {
            delay(15_000)
            if (gen == generation && !socketOpened) {
                record("Handshake timed out after 15s")
                ws.cancel()
            }
        }

        try {
            closed.await()
        } finally {
            watchdog.cancel()
            watchJob?.cancel()
            watchJob = null
            if (gen == generation) {
                socketOpened = false
                _phase.value = Phase.OFFLINE
                if (_status.value != Status.LOST) _status.value = Status.LOST
            }
            if (webSocket === ws) webSocket = null
            ws.cancel()
        }
        throw ClosedConnection()
    }

    private fun startWatchLoop(gen: Int) {
        watchJob?.cancel()
        compPage = 0
        watchJob = scope.launch {
            var tick = 0
            while (isActive && gen == generation) {
                sendWatchPage()
                if (tick % 10 == 0) sendWatchObjects()
                tick += 1
                delay(1_000)
            }
        }
    }

    private fun sendWatchPage() {
        val pairs = buildJsonArray {
            for (spec in Catalogue.stats) {
                add(buildJsonArray {
                    add(spec.base)
                    add(spec.permutation)
                })
            }
            val start = compPage * MAX_COMPENDIUM_PAGE
            if (start < staticData.compendiumPairs.size) {
                val end = minOf(start + MAX_COMPENDIUM_PAGE, staticData.compendiumPairs.size)
                for (index in start until end) {
                    val pair = staticData.compendiumPairs[index]
                    add(buildJsonArray {
                        add(pair.base)
                        add(pair.entryID)
                    })
                }
            }
        }
        compPage = (compPage + 1) % compendiumPages
        sendJson(buildJsonObject {
            put("cmd", "watchStats")
            put("stats", pairs)
        })
    }

    private fun sendWatchObjects() {
        val models = buildJsonArray {
            for (model in staticData.watchedObjectModels) {
                add(buildJsonArray { add(model) })
            }
        }
        sendJson(buildJsonObject {
            put("cmd", "watchObjects")
            put("models", models)
        })
    }

    private fun sendWaypoint(point: WorldPoint) {
        sendJson(buildJsonObject {
            put("cmd", "setWaypoint")
            put("x", point.x)
            put("y", point.y)
        })
    }

    private fun sendJson(value: JsonObject) {
        val text = json.encodeToString(JsonObject.serializer(), value)
        if (text.toByteArray().size >= 4_096) {
            record("Dropped a message over the plugin's 4 KB limit")
            return
        }
        webSocket?.send(text)
    }

    private fun handleMessage(text: String) {
        val decoded = runCatching { json.decodeFromString<WorldState>(text) }.getOrNull() ?: return
        pluginProtocol = decoded.protocol ?: 1
        _pluginVersion.value = decoded.version ?: "1.0.0 or older"
        if (decoded.type == "paused") {
            pausedAt = System.currentTimeMillis()
            _phase.value = Phase.OPEN
            _status.value = Status.PAUSED
            return
        }
        if (decoded.type != null && decoded.type != "state") return
        pausedAt = null

        if (!sessionReceivedState) {
            sessionReceivedState = true
            _hasConnected.value = true
            preferences.rememberHost(preferences.host.value)
            record("First state received")
        }
        _state.value = decoded
        _lastStateAt.value = System.currentTimeMillis()
        _lastError.value = null
        _phase.value = Phase.OPEN
        _status.value = Status.LIVE

        if (!resentWaypoint) {
            _companionWaypoint.value?.let { point ->
                resentWaypoint = true
                sendWaypoint(point)
            }
        }

        mergeCompendiumStats(decoded)
        appendTrail(decoded.playerPoint)
        rebuildNearby(decoded)
    }

    private fun mergeCompendiumStats(state: WorldState) {
        val stats = state.stats ?: return
        val nextValues = _compStats.value.toMutableMap()
        val nextSeen = _compSeenKeys.value.toMutableSet()
        for ((key, element) in stats) {
            if (key !in staticData.compendiumKeys) continue
            nextSeen += key
            (element as? JsonPrimitive)?.doubleOrNull?.let { nextValues[key] = it }
        }
        _compStats.value = nextValues
        _compSeenKeys.value = nextSeen
    }

    private fun appendTrail(point: WorldPoint) {
        val trail = _trail.value.toMutableList()
        val last = trail.lastOrNull()?.lastOrNull()
        if (last == null) {
            _trail.value = listOf(listOf(point))
            return
        }
        val distance = last.distanceTo(point)
        when {
            distance > 650 -> trail += listOf(point)
            distance >= 1.5 -> {
                trail[trail.lastIndex] = trail.last() + point
                _trailDistanceMeters.value += distance
            }
        }
        var total = trail.sumOf { it.size }
        while (total > 6_000 && trail.isNotEmpty() && trail.first().size > 1) {
            val drop = minOf(500, trail.first().size)
            trail[0] = trail.first().drop(drop)
            total -= drop
        }
        _trail.value = trail
    }

    private fun rebuildNearby(state: WorldState) {
        val nearby = state.nearby
        if (nearby == null) {
            if (_nearby.value.isNotEmpty()) {
                _nearby.value = emptyList()
                _liveCounts.value = emptyMap()
            }
            return
        }

        val items = mutableListOf<NearbyItem>()
        for ((index, ped) in nearby.pedItems().withIndex()) {
            val model = staticData.pedModels[ped.hash]
            val baseKind = model?.kind ?: LiveKind.ANIMAL
            val kind = if (baseKind == LiveKind.ANIMAL && ped.quality == 2) LiveKind.PERFECT else baseKind
            val name = model?.name ?: "Unknown (0x${ped.hash.toString(16)})"
            items += NearbyItem(
                id = "ped-$index-${ped.hash}",
                kind = kind,
                name = name,
                point = ped.point,
                dead = ped.dead,
                quality = ped.quality,
            )
        }
        val plants = mutableListOf<NearbyItem>()
        for ((index, obj) in nearby.objectItems().withIndex()) {
            val herb = staticData.plantModels[obj.model]
            if (herb != null) {
                // A plant is several objects (stalks, flowers) a metre or two apart: show one marker per plant.
                if (plants.none { it.model == herb && it.point.distanceTo(obj.point) < PLANT_MERGE_METRES }) {
                    plants += NearbyItem(
                        id = "plant-$index-$herb",
                        kind = LiveKind.PLANT,
                        name = staticData.plantNames[herb] ?: herb,
                        point = obj.point,
                        dead = false,
                        quality = -1,
                        model = herb,
                    )
                }
                continue
            }
            val kind = staticData.liveObjectKind[obj.model] ?: continue
            items += NearbyItem(
                id = "obj-$index-${obj.model}",
                kind = kind,
                name = staticData.objectLabel(obj.model),
                point = obj.point,
                dead = false,
                quality = -1,
                model = obj.model,
            )
        }

        items += plants

        if (items == lastNearbySignature) return
        lastNearbySignature = items
        _nearby.value = items
        _liveCounts.value = items.groupingBy { it.kind.key }.eachCount()
    }

    private fun startTicker() {
        scope.launch {
            while (isActive) {
                val last = _lastStateAt.value
                val age = if (last == null) Long.MAX_VALUE else System.currentTimeMillis() - last
                _status.value = when (_phase.value) {
                    Phase.IDLE -> Status.IDLE
                    Phase.CONNECTING -> Status.CONNECTING
                    Phase.OFFLINE -> Status.LOST
                    Phase.OPEN -> if (isPaused()) Status.PAUSED else if (age < 5_000) Status.LIVE else Status.WAITING
                }
                delay(1_000)
            }
        }
    }

    fun isEnabled(layerKey: String): Boolean = layerKey in preferences.layers.value

    fun toggleLayer(key: String) {
        preferences.setLayer(key, !isEnabled(key))
    }

    fun setGroup(group: String, enabled: Boolean) {
        val next = preferences.layers.value.toMutableSet()
        for (category in staticData.categories.filter { it.group == group }) {
            if (enabled) next += category.key else next -= category.key
        }
        if (group == "Nearby (live)") {
            for (kind in LiveKind.entries) {
                if (enabled) next += kind.key else next -= kind.key
            }
        }
        preferences.setLayers(next)
    }

    fun resetLayers() {
        preferences.setLayers(staticData.defaultLayerKeys)
    }

    fun isLiveVisible(item: NearbyItem): Boolean = when (item.kind) {
        LiveKind.ANIMAL, LiveKind.PERFECT, LiveKind.FISH, LiveKind.HORSE ->
            preferences.speciesFilter.value.isEmpty() || item.name in preferences.speciesFilter.value
        LiveKind.PLANT, LiveKind.GOLD, LiveKind.MONEY -> true
    }

    fun toggleSpecies(name: String) {
        val next = preferences.speciesFilter.value.toMutableSet()
        if (!next.add(name)) next.remove(name)
        preferences.setSpeciesFilter(next)
    }

    fun clearSpeciesFilter() {
        preferences.setSpeciesFilter(emptySet())
    }

    fun setAutoConnect(value: Boolean) = preferences.setAutoConnect(value)
    fun setShowTrail(value: Boolean) = preferences.setShowTrail(value)
    fun setHaptics(value: Boolean) = preferences.setHaptics(value)
    fun setKeepAwake(value: Boolean) = preferences.setKeepAwake(value)

    fun setWaypoint(point: WorldPoint, label: String? = null) {
        val clamped = WorldPoint(
            x = point.x.coerceIn(-9_999.0, 9_999.0),
            y = point.y.coerceIn(-9_999.0, 9_999.0),
        )
        _companionWaypoint.value = clamped
        _companionWaypointLabel.value = label
        sendWaypoint(clamped)
        if (socketOpened) resentWaypoint = true
    }

    fun clearWaypoint() {
        if (_companionWaypoint.value == null) return
        _companionWaypoint.value = null
        _companionWaypointLabel.value = null
        sendJson(buildJsonObject { put("cmd", "clearWaypoint") })
    }

    fun clearTrail() {
        _trail.value = listOf(emptyList())
        _trailDistanceMeters.value = 0.0
    }

    fun value(spec: StatSpec): Double? = _state.value?.stat(spec.key)

    fun compValue(base: String, entry: CompendiumEntry): Double? =
        _compStats.value["$base|${entry.id}"]

    fun compInteractionCount(entry: CompendiumEntry): Int {
        val bases = when (entry.category) {
            "animals" -> listOf("KILLED", "SKINNED", "TRACKED")
            "fish" -> listOf("CAUGHT")
            "herbs" -> listOf("PICK")
            else -> emptyList()
        }
        return bases.count { (_compStats.value["$it|${entry.id}"] ?: 0.0) > 0.0 }
    }

    fun compEntryLogged(entry: CompendiumEntry): Boolean = compInteractionCount(entry) > 0

    fun compDone(category: CompendiumCategory): Int = category.entries.count { compEntryLogged(it) }

    fun discoveredCount(key: String): Int? = _state.value?.compendium?.get(key)

    fun challengeTotal(): Int = Catalogue.challenges.sumOf { _state.value?.challenges?.get(it.key)?.rank ?: 0 }

    fun challengeMaxTotal(): Int = Catalogue.challenges.sumOf { _state.value?.challenges?.get(it.key)?.max ?: 0 }

    val compendiumScanProgress: Double
        get() {
            val total = staticData.compendiumPairs.size
            if (total == 0) return 1.0
            return (_compSeenKeys.value.size.toDouble() / total).coerceIn(0.0, 1.0)
        }

    val compendiumPageCount: Int get() = compendiumPages

    fun filteredNearbyCount(): Int =
        if (preferences.speciesFilter.value.isEmpty()) _nearby.value.size
        else _nearby.value.count { isLiveVisible(it) }

    fun filteredSpeciesCount(): Int = _nearby.value.count { item ->
        item.kind in setOf(LiveKind.ANIMAL, LiveKind.PERFECT, LiveKind.FISH, LiveKind.HORSE) &&
            item.name in preferences.speciesFilter.value
    }

    fun speciesFilterSummary(): String {
        val names = preferences.speciesFilter.value.sorted()
        return when {
            names.isEmpty() -> "All animals"
            names.size == 1 -> names[0]
            names.size == 2 -> names.joinToString(" · ")
            else -> "${names.size} species"
        }
    }

    fun nearestSettlement(): String? {
        val player = _state.value?.playerPoint ?: return null
        var best: Pair<String, Double>? = null
        for (category in staticData.categories.filter { it.group == "Shops" }) {
            for (poi in category.points) {
                val comma = poi.name.lastIndexOf(',')
                if (comma < 0) continue
                val town = poi.name.substring(comma + 1).trim()
                val distance = poi.point.distanceTo(player)
                if (distance < (best?.second ?: Double.MAX_VALUE)) best = town to distance
            }
        }
        return best?.takeIf { it.second < 2_600 }?.first
    }

    /** Set when the plugin speaks a different protocol than this app, so one of them needs updating. */
    fun protocolProblem(): String? {
        val theirs = pluginProtocol ?: return null
        return when {
            theirs < PROTOCOL -> "The plugin on your PC is outdated. Install the latest rdr2_companion.asi from GitHub."
            theirs > PROTOCOL -> "This app is older than the plugin on your PC. Update the app."
            else -> null
        }
    }

    fun statusDetail(): String {
        if (isPaused()) return "You are in Red Dead Online. The companion works in Story Mode only."
        if (_phase.value == Phase.OPEN) protocolProblem()?.let { return it }
        val last = _lastStateAt.value
        if (last != null) {
            val age = (System.currentTimeMillis() - last) / 1000
            return when {
                age < 2 -> "Live from Story Mode"
                age < 60 -> "Last update ${age}s ago"
                else -> "Last update ${age / 60}m ago"
            }
        }
        if (socketOpened) return "WebSocket connected. Waiting for the game to send state."
        _lastError.value?.let { return it }
        return if (preferences.host.value.isNotEmpty()) {
            "Connecting to ${preferences.host.value}:$PORT"
        } else {
            "No gaming PC configured"
        }
    }

    fun waypointDistance(): Double? {
        val player = _state.value?.playerPoint ?: return null
        val waypoint = _companionWaypoint.value ?: return null
        return player.distanceTo(waypoint)
    }

    fun waypointBearing(): Double? {
        val player = _state.value?.playerPoint ?: return null
        val waypoint = _companionWaypoint.value ?: return null
        return player.bearingTo(waypoint)
    }

    private fun record(message: String) {
        val stamp = java.text.SimpleDateFormat("HH:mm:ss", java.util.Locale.US).format(java.util.Date())
        val next = (_connectionLog.value + "[$stamp] $message").takeLast(80)
        _connectionLog.value = next
    }

    private fun recordError(error: Throwable) {
        record("Error ${error.javaClass.simpleName}: ${error.message ?: "unknown"}")
    }

    private fun friendly(error: Throwable, host: String): String = when (error) {
        is ClosedConnection -> "The connection to $host:$PORT closed. Retrying…"
        is java.net.UnknownHostException -> "Couldn't find $host. Check the address or the Tailscale machine name."
        is java.net.SocketTimeoutException -> "$host didn't answer. Check the plugin log, Windows Firewall, and Tailscale."
        is java.net.ConnectException -> "Can't reach $host:$PORT. Check that the game is running, the plugin is listening, and the firewall allows port $PORT."
        else -> "Connection lost (${error.message ?: "unknown error"}). Retrying $host:$PORT…"
    }

    private fun normalizeHost(raw: String): String {
        var value = raw.trim()
        if (value.isEmpty()) return ""
        value = value.substringAfter("://", value)
        value = value.substringBefore('/').substringBefore('?')
        val colon = value.lastIndexOf(':')
        if (colon > 0 && !value.contains("]") && value.substring(colon + 1).all { it.isDigit() }) {
            value = value.substring(0, colon)
        }
        return value.trim()
    }

    companion object {
        const val PORT = 8765
        /** The plugin protocol this app speaks. Raise it together with the plugin's PROTOCOL. */
        const val PROTOCOL = 1
        const val MAX_COMPENDIUM_PAGE = 70
        const val PLANT_MERGE_METRES = 3.0
    }
}

private class ClosedConnection : Exception("closed")
