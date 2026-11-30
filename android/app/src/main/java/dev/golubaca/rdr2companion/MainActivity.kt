package dev.golubaca.rdr2companion

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import dev.golubaca.rdr2companion.ui.RDR2Root
import dev.golubaca.rdr2companion.ui.RDR2Theme

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        val container = (application as RDR2Application).container
        setContent {
            RDR2Theme {
                RDR2Root(container)
            }
        }
    }
}
