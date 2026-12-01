package dev.golubaca.rdr2companion.data

import android.content.Context
import dev.golubaca.rdr2companion.BuildConfig
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import okhttp3.OkHttpClient
import okhttp3.Request
import java.io.File
import java.security.MessageDigest
import java.util.concurrent.TimeUnit

/**
 * The game data JSON (data/v1 in the repo). The APK bundles a copy; [update] downloads newer files from GitHub Pages.
 * Downloads live in a folder tied to this app build, so an app update always starts from its own bundled data.
 */
class DataFiles(private val context: Context) {
    private val dir = File(context.filesDir, "$PREFIX${BuildConfig.VERSION_CODE}")
    private val client = OkHttpClient.Builder()
        .connectTimeout(10, TimeUnit.SECONDS)
        .readTimeout(30, TimeUnit.SECONDS)
        .build()
    private var lastCheck = 0L

    init {
        context.filesDir.listFiles()?.filter { it.name.startsWith(PREFIX) && it != dir }?.forEach { it.deleteRecursively() }
    }

    fun read(name: String): String = bytes(name).decodeToString()

    private fun bytes(name: String): ByteArray =
        File(dir, name).takeIf { it.isFile }?.readBytes() ?: context.assets.open(name).use { it.readBytes() }

    /**
     * Downloads every file whose hash differs from the manifest on GitHub Pages. Returns true when something changed,
     * so the caller can reload. Checks at most once an hour; failures (offline, bad file) keep the current data.
     */
    suspend fun update(): Boolean = withContext(Dispatchers.IO) {
        val now = System.currentTimeMillis()
        if (now - lastCheck < CHECK_INTERVAL_MS) return@withContext false
        runCatching {
            val manifest = Json.parseToJsonElement(fetch("manifest.json").decodeToString()).jsonObject
            lastCheck = now  // only once online; offline launches try again next time the app opens
            val files = manifest["files"] as? JsonObject ?: return@runCatching false
            val staged = files.mapNotNull { (name, value) ->
                val hash = value.jsonPrimitive.content
                if (!SAFE_NAME.matches(name)) return@mapNotNull null
                // Files this build doesn't bundle are for newer app versions; it wouldn't read them.
                val current = runCatching { bytes(name) }.getOrNull() ?: return@mapNotNull null
                if (sha256(current) == hash) return@mapNotNull null
                val data = fetch(name)
                check(sha256(data) == hash) { "$name: hash mismatch" }
                name to data
            }
            if (staged.isEmpty()) return@runCatching false
            // Write everything to temp files first, so a failed download never leaves a mix of old and new files.
            dir.mkdirs()
            val temps = staged.map { (name, data) -> File(dir, "$name.tmp").apply { writeBytes(data) } to File(dir, name) }
            temps.forEach { (temp, target) -> check(temp.renameTo(target)) { "could not save ${target.name}" } }
            true
        }.getOrDefault(false)
    }

    private fun fetch(name: String): ByteArray {
        val request = Request.Builder().url("$BASE_URL/$name").build()
        client.newCall(request).execute().use { response ->
            check(response.isSuccessful) { "$name: HTTP ${response.code}" }
            return response.body.bytes()
        }
    }

    private fun sha256(data: ByteArray): String =
        MessageDigest.getInstance("SHA-256").digest(data).joinToString("") { "%02x".format(it) }

    companion object {
        const val BASE_URL = "https://golubaca.github.io/rdr2-unofficial-companion/data/v1"
        private const val PREFIX = "data-v1-"
        private const val CHECK_INTERVAL_MS = 60 * 60 * 1000L
        private val SAFE_NAME = Regex("[a-z_]+\\.json")
    }
}
