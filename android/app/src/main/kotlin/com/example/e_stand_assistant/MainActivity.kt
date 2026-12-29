package com.example.e_stand_assistant

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    // When a home-screen widget tap arrives while MainActivity is already
    // alive (singleTask reuses the running instance), store the new intent
    // on the activity so plugins reading getIntent() — including
    // home_widget — pick up the fresh URI instead of the original
    // launcher intent.
    override fun onNewIntent(intent: Intent) {
        setIntent(intent)
        super.onNewIntent(intent)
    }
}
