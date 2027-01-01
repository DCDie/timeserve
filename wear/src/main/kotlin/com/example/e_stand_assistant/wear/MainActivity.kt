package com.example.e_stand_assistant.wear

import android.content.Intent
import android.os.Bundle
import android.view.HapticFeedbackConstants
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalView
import androidx.wear.compose.navigation.SwipeDismissableNavHost
import androidx.wear.compose.navigation.composable
import androidx.wear.compose.navigation.rememberSwipeDismissableNavController

/** Кнопка «Записать» на плитке. */
const val EXTRA_RECORD = "record"

class MainActivity : ComponentActivity() {
    private var recordRequested by mutableStateOf(false)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (savedInstanceState == null) recordRequested = intent.getBooleanExtra(EXTRA_RECORD, false)
        Watch.sync(this)
        setContent { App() }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        recordRequested = intent.getBooleanExtra(EXTRA_RECORD, false)
    }

    @Composable
    private fun App() {
        val version by Watch.changes.collectAsState()
        val store = remember { Watch.store(this) }
        val nav = rememberSwipeDismissableNavController()
        val view = LocalView.current
        fun view(now: Long) = version.let { store.view(now) }
        fun haptic() = view.performHapticFeedback(HapticFeedbackConstants.CONFIRM)
        fun home() = nav.popBackStack("home", false)

        TimeServeTheme {
            SwipeDismissableNavHost(nav, startDestination = "home") {
                composable("home") {
                    val now = rememberNow(60_000)
                    val s = view(now)
                    val timer = s.timer
                    if (timer == null) {
                        StartScreen(
                            s,
                            onStart = { store.start()?.let { haptic(); Watch.send(this@MainActivity, it) } },
                            onManual = { nav.navigate("manual") },
                            onMonth = { nav.navigate("month") },
                        )
                    } else {
                        TimerScreen(
                            timer,
                            onRecord = { nav.navigate("record/$timer") },
                            onReset = { store.reset()?.let { Watch.send(this@MainActivity, it) } },
                        )
                    }
                }
                composable("month") { MonthScreen(view(rememberNow(60_000))) }
                val save = { minutes: Int, day: String, start: Long? ->
                    store.save(minutes, day, start)?.let {
                        haptic()
                        Watch.send(this@MainActivity, it)
                        nav.navigate("saved/${it.id}/$minutes/$day") { popUpTo("home") }
                    }
                    Unit
                }
                composable("manual") { EntryScreen(null, save) }
                composable("record/{start}") { entry ->
                    EntryScreen(entry.arguments?.getString("start")?.toLongOrNull(), save)
                }
                composable("saved/{id}/{minutes}/{day}") { entry ->
                    val args = entry.arguments
                    SavedScreen(
                        view(rememberNow(60_000)),
                        minutes = args?.getString("minutes")?.toIntOrNull() ?: 0,
                        day = args?.getString("day").orEmpty(),
                        onDone = { home() },
                        onUndo = {
                            args?.getString("id")?.let { id -> store.undo(id) }
                                ?.let { Watch.send(this@MainActivity, it) }
                            home()
                        },
                    )
                }
            }
            // После NavHost: до него у навигации нет графа.
            LaunchedEffect(recordRequested) {
                if (recordRequested) {
                    recordRequested = false
                    home()
                    store.view().timer?.let { nav.navigate("record/$it") }
                }
            }
            RejectedDialog(visible = version.let { store.rejectedAlert }) {
                store.clearRejectedAlert()
                Watch.changed(this@MainActivity)
                home() // «Записано» уже неправда
            }
        }
    }
}
