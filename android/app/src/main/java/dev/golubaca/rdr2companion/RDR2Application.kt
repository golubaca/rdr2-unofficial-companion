package dev.golubaca.rdr2companion

import android.app.Application
import android.content.Context
import dev.golubaca.rdr2companion.data.DataFiles
import dev.golubaca.rdr2companion.data.GameRepository
import dev.golubaca.rdr2companion.data.GuideData
import dev.golubaca.rdr2companion.data.GuideStore
import dev.golubaca.rdr2companion.data.Preferences
import dev.golubaca.rdr2companion.data.StaticData
import dev.golubaca.rdr2companion.map.TileStore

class RDR2Application : Application() {
    lateinit var container: AppContainer
        private set

    override fun onCreate() {
        super.onCreate()
        container = AppContainer(this)
    }
}

class AppContainer(context: Context) {
    private val dataFiles = DataFiles(context)
    val staticData = StaticData(dataFiles)
    val preferences = Preferences(context, staticData)
    val game = GameRepository(context, staticData, preferences)
    val guideData = GuideData(dataFiles)
    val guide = GuideStore(context, guideData)
    val tiles = TileStore(context)

    /** Pulls changed data from GitHub Pages and swaps it in while the app is open. */
    suspend fun updateData() {
        if (dataFiles.update()) {
            staticData.reload()
            guideData.reload()
        }
    }
}
