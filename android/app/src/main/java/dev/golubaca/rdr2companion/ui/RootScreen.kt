package dev.golubaca.rdr2companion.ui

import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalView
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LifecycleEventEffect
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import dev.golubaca.rdr2companion.AppContainer

@Composable
fun RDR2Root(container: AppContainer) {
    val game = container.game
    val host by game.host.collectAsStateWithLifecycle()
    val keepAwake by game.keepAwake.collectAsStateWithLifecycle()
    val view = LocalView.current

    LaunchedEffect(Unit) { game.start() }
    LifecycleEventEffect(Lifecycle.Event.ON_RESUME) { game.appBecameActive() }
    DisposableEffect(keepAwake) {
        view.keepScreenOn = keepAwake
        onDispose { view.keepScreenOn = false }
    }

    if (host.isBlank()) {
        ConnectScreen(container)
    } else {
        MainTabs(container, Modifier.fillMaxSize())
    }
}
