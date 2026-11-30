package dev.golubaca.rdr2companion.map

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.util.LruCache
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient
import okhttp3.Request
import java.io.File
import kotlin.math.max
import kotlin.math.min

/**
 * Rockstar's Social Club map tiles, cached in memory and on disk so the map
 * keeps working after the first look and during short connection drops.
 */
class TileStore(context: Context) {
    private val cacheDirectory = File(context.cacheDir, "map-tiles")
    private val client = OkHttpClient.Builder().build()
    private val memory = object : LruCache<TileKey, Bitmap>(200) {
        override fun sizeOf(key: TileKey, value: Bitmap): Int = 1
    }
    private val loading = mutableSetOf<TileKey>()
    private val failed = mutableMapOf<TileKey, Long>()
    private val pending = ArrayDeque<TileKey>()
    private val lowPriority = ArrayDeque<TileKey>()
    private val queued = mutableSetOf<TileKey>()
    private var active = 0
    private var requestedOverview = false
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    private val _revision = MutableStateFlow(0)
    val revision = _revision.asStateFlow()

    fun image(key: TileKey): Bitmap? = memory.get(key)

    fun ancestor(key: TileKey): Pair<TileKey, Bitmap>? {
        if (key.z <= MapCamera.MIN_LAYER_ZOOM) return null
        for (levels in 1..4) {
            val z = key.z - levels
            if (z < MapCamera.MIN_LAYER_ZOOM) return null
            val parent = TileKey(z, key.x shr levels, key.y shr levels)
            val image = memory.get(parent)
            if (image != null) return parent to image
        }
        return null
    }

    fun request(keys: List<TileKey>, includeParents: Boolean = true) {
        val additions = mutableListOf<TileKey>()
        for (key in keys) {
            if (!valid(key)) continue
            additions += key
            if (includeParents && key.z > MapCamera.MIN_LAYER_ZOOM) {
                additions += TileKey(key.z - 1, key.x shr 1, key.y shr 1)
            }
        }
        for (key in additions) {
            if (shouldQueue(key)) {
                pending.addLast(key)
                queued += key
            }
        }
        if (pending.size > MAX_PENDING) {
            val excess = pending.size - MAX_PENDING
            repeat(excess) {
                val key = pending.removeFirst()
                queued -= key
            }
        }
        pump()
    }

    fun prefetchOverview() {
        if (requestedOverview) return
        requestedOverview = true
        for (z in MapCamera.MIN_LAYER_ZOOM..4) {
            for (y in 0 until MapCamera.tileCountY(z)) {
                for (x in 0 until MapCamera.tileCountX(z)) {
                    val key = TileKey(z, x, y)
                    if (!shouldQueue(key)) continue
                    lowPriority.addLast(key)
                    queued += key
                }
            }
        }
        pump()
    }

    private fun shouldQueue(key: TileKey): Boolean {
        if (memory.get(key) != null || key in loading || key in queued) return false
        val failedAt = failed[key]
        if (failedAt != null && System.currentTimeMillis() - failedAt < 90_000) return false
        return true
    }

    private fun pump() {
        while (active < MAX_CONCURRENT) {
            val key = if (pending.isNotEmpty()) pending.removeFirst()
            else if (lowPriority.isNotEmpty()) lowPriority.removeFirst()
            else return
            queued -= key
            if (memory.get(key) != null || !valid(key)) continue
            active += 1
            loading += key
            scope.launch { load(key) }
        }
    }

    private suspend fun load(key: TileKey) {
        try {
            var data = readFromDisk(key)
            if (data == null) {
                data = runCatching {
                    val request = Request.Builder().url(key.url).build()
                    client.newCall(request).execute().use { response ->
                        if (response.isSuccessful) response.body?.bytes() else null
                    }
                }.getOrNull()
                if (data != null) writeToDisk(key, data)
            }
            val bitmap = data?.let { BitmapFactory.decodeByteArray(it, 0, it.size) }
            withContext(Dispatchers.Main) {
                if (bitmap != null) {
                    memory.put(key, bitmap)
                    _revision.value += 1
                } else {
                    failed[key] = System.currentTimeMillis()
                }
            }
        } finally {
            withContext(Dispatchers.Main) {
                active = max(0, active - 1)
                loading -= key
                pump()
            }
        }
    }

    private suspend fun readFromDisk(key: TileKey): ByteArray? = withContext(Dispatchers.IO) {
        runCatching { File(cacheDirectory, key.relativePath).readBytes() }.getOrNull()
    }

    private suspend fun writeToDisk(key: TileKey, data: ByteArray) = withContext(Dispatchers.IO) {
        runCatching {
            val file = File(cacheDirectory, key.relativePath)
            file.parentFile?.mkdirs()
            file.writeBytes(data)
        }
    }

    private fun valid(key: TileKey): Boolean {
        if (key.z !in MapCamera.MIN_LAYER_ZOOM..MapCamera.MAX_LAYER_ZOOM) return false
        return key.x >= 0 && key.y >= 0 &&
            key.x < MapCamera.tileCountX(key.z) && key.y < MapCamera.tileCountY(key.z)
    }

    suspend fun cacheSize(): Long = withContext(Dispatchers.IO) {
        if (!cacheDirectory.exists()) return@withContext 0L
        cacheDirectory.walkTopDown().filter { it.isFile }.sumOf { it.length() }
    }

    suspend fun clear() = withContext(Dispatchers.IO) {
        cacheDirectory.deleteRecursively()
        withContext(Dispatchers.Main) {
            memory.evictAll()
            _revision.value += 1
        }
    }

    companion object {
        private const val MAX_CONCURRENT = 6
        private const val MAX_PENDING = 240
    }
}
