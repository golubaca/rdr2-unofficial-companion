package dev.golubaca.rdr2companion.data

import android.content.Context
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

class Preferences(context: Context, staticData: StaticData) {
    private val prefs = context.getSharedPreferences("rdr2-companion", Context.MODE_PRIVATE)

    private val _host = MutableStateFlow(prefs.getString("host", "") ?: "")
    val host: StateFlow<String> = _host.asStateFlow()

    private val _autoConnect = MutableStateFlow(prefs.getBoolean("autoConnect", true))
    val autoConnect: StateFlow<Boolean> = _autoConnect.asStateFlow()

    private val _recentHosts = MutableStateFlow(
        prefs.getString("recentHostsList", null)?.split("\n")?.filter { it.isNotBlank() }
            ?: prefs.getStringSet("recentHosts", emptySet())?.toList().orEmpty(),
    )
    val recentHosts: StateFlow<List<String>> = _recentHosts.asStateFlow()

    private val _layers = MutableStateFlow(
        prefs.getStringSet("layerKeys", staticData.defaultLayerKeys)?.toSet() ?: staticData.defaultLayerKeys,
    )
    val layers: StateFlow<Set<String>> = _layers.asStateFlow()

    init {
        // The Plants layer arrived after the first release; saved layer lists predate it. Turn it on once, then leave it.
        if (!prefs.getBoolean("plantLayerSeeded", false)) {
            prefs.edit().putBoolean("plantLayerSeeded", true).apply()
            setLayers(_layers.value + LiveKind.PLANT.key)
        }
    }

    private val _showTrail = MutableStateFlow(prefs.getBoolean("showTrail", true))
    val showTrail: StateFlow<Boolean> = _showTrail.asStateFlow()

    private val _haptics = MutableStateFlow(prefs.getBoolean("haptics", true))
    val haptics: StateFlow<Boolean> = _haptics.asStateFlow()

    private val _keepAwake = MutableStateFlow(prefs.getBoolean("keepAwake", true))
    val keepAwake: StateFlow<Boolean> = _keepAwake.asStateFlow()

    private val _speciesFilter = MutableStateFlow(prefs.getStringSet("speciesFilter", emptySet())?.toSet() ?: emptySet())
    val speciesFilter: StateFlow<Set<String>> = _speciesFilter.asStateFlow()

    fun setHost(value: String) {
        _host.value = value
        prefs.edit().putString("host", value).apply()
    }

    fun setAutoConnect(value: Boolean) {
        _autoConnect.value = value
        prefs.edit().putBoolean("autoConnect", value).apply()
    }

    fun setRecentHosts(value: List<String>) {
        val trimmed = value.distinct().take(5)
        _recentHosts.value = trimmed
        prefs.edit()
            .putString("recentHostsList", trimmed.joinToString("\n"))
            .remove("recentHosts")
            .apply()
    }

    fun rememberHost(value: String) {
        setRecentHosts(listOf(value) + _recentHosts.value.filter { it != value })
    }

    fun setLayers(value: Set<String>) {
        _layers.value = value
        prefs.edit().putStringSet("layerKeys", value).apply()
    }

    fun setLayer(key: String, enabled: Boolean) {
        val next = _layers.value.toMutableSet()
        if (enabled) next.add(key) else next.remove(key)
        setLayers(next)
    }

    fun setShowTrail(value: Boolean) {
        _showTrail.value = value
        prefs.edit().putBoolean("showTrail", value).apply()
    }

    fun setHaptics(value: Boolean) {
        _haptics.value = value
        prefs.edit().putBoolean("haptics", value).apply()
    }

    fun setKeepAwake(value: Boolean) {
        _keepAwake.value = value
        prefs.edit().putBoolean("keepAwake", value).apply()
    }

    fun setSpeciesFilter(value: Set<String>) {
        _speciesFilter.value = value
        prefs.edit().putStringSet("speciesFilter", value).apply()
        if (value.isNotEmpty()) {
            val next = _layers.value.toMutableSet()
            next += setOf(
                LiveKind.ANIMAL.key,
                LiveKind.PERFECT.key,
                LiveKind.FISH.key,
                LiveKind.HORSE.key,
            )
            setLayers(next)
        }
    }

    fun clearHost() {
        _host.value = ""
        prefs.edit().remove("host").apply()
    }
}
