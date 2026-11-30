package dev.golubaca.rdr2companion.data

import android.content.Context
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

/** The user's own crafting checklist. The game does not expose crafting progress. */
class GuideStore(
    context: Context,
    private val guideData: GuideData,
) {
    private val preferences = context.getSharedPreferences("rdr2-guide", Context.MODE_PRIVATE)
    private val _completed = MutableStateFlow(
        preferences.getStringSet("guideCompleted", emptySet())?.toSet() ?: emptySet(),
    )
    val completed: StateFlow<Set<String>> = _completed.asStateFlow()

    fun isDone(item: CraftItem): Boolean = item.id in _completed.value
    fun isDone(id: String): Boolean = id in _completed.value

    fun toggle(item: CraftItem) {
        val next = _completed.value.toMutableSet()
        if (!next.add(item.id)) next.remove(item.id)
        set(next)
    }

    fun setDone(id: String, done: Boolean) {
        val next = _completed.value.toMutableSet()
        if (done) next.add(id) else next.remove(id)
        set(next)
    }

    fun completedCount(items: List<CraftItem>): Int = items.count { it.id in _completed.value }

    fun progress(items: List<CraftItem>): Double =
        if (items.isEmpty()) 0.0 else completedCount(items).toDouble() / items.size

    fun completedItems(): List<CraftItem> {
        val order = mapOf("trapper" to 0, "camp" to 1, "fence" to 2, "recipe" to 3)
        return guideData.crafting.allCraftItems
            .filter { it.id in _completed.value }
            .sortedWith(compareBy<CraftItem> { order[it.source] ?: 9 }.thenBy { it.name })
    }

    fun clear() = set(emptySet())

    private fun set(value: Set<String>) {
        _completed.value = value
        preferences.edit().putStringSet("guideCompleted", value).apply()
    }
}
