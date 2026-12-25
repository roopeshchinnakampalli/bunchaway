package com.roopesh.bunchaway

import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import com.roopesh.bunchaway.ui.BunchawayApp
import com.roopesh.bunchaway.ui.BunchawayTheme

class MainActivity : ComponentActivity() {
    private val app: AppViewModel by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        if (savedInstanceState == null) readInvite(intent)
        if (BuildConfig.DEBUG) intent.getStringExtra("demo")?.let(app::showDemo)
        setContent { BunchawayTheme { BunchawayApp(app) } }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        readInvite(intent)
    }

    /** bunchaway://join/ABC234 */
    private fun readInvite(intent: Intent?) {
        val link = intent?.data ?: return
        if (link.scheme == "bunchaway" && link.host == "join") app.pendingCode = link.lastPathSegment?.uppercase()?.take(6)
    }
}
