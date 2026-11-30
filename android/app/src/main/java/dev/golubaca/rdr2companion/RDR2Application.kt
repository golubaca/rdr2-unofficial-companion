package dev.golubaca.rdr2companion

import android.app.Application
import android.content.Context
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
    val staticData = StaticData(context)
    val preferences = Preferences(context, staticData)
    val game = GameRepository(context, staticData, preferences)
    val guideData = GuideData(context)
    val guide = GuideStore(context, guideData)
    val tiles = TileStore(context)
}
