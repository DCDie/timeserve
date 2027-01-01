package com.example.e_stand_assistant

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var watch: WatchBridge? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "timeserve/updater")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "check" -> Updater.check(this, call.arguments<Boolean>() == true, result)
                    "update" -> Updater.update(this, result)
                    else -> result.notImplemented()
                }
            }
        watch = WatchBridge(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        watch?.close()
        watch = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onResume() {
        super.onResume()
        Updater.resumed(this)
    }

    override fun onPause() {
        Updater.paused(this)
        super.onPause()
    }

    override fun onDestroy() {
        Updater.destroyed(this)
        super.onDestroy()
    }

    // When a home-screen widget tap arrives while MainActivity is already
    // alive (singleTask reuses the running instance), store the new intent
    // on the activity so plugins reading getIntent() — including
    // home_widget — pick up the fresh URI instead of the original
    // launcher intent.
    override fun onNewIntent(intent: Intent) {
        setIntent(intent)
        super.onNewIntent(intent)
        // Flutter 3.50 передаёт ссылку в Dart только от самого приложения или если
        // фильтр объявлен на этой activity, а он на AuthRedirectActivity — отдаём сами.
        timeserveLink(intent)?.let { flutterEngine?.navigationChannel?.pushRouteInformation(it) }
    }

    // То же для холодного запуска по ссылке.
    override fun getInitialRoute(): String? = timeserveLink(intent) ?: super.getInitialRoute()

    private fun timeserveLink(intent: Intent): String? =
        intent.data?.takeIf { it.scheme == "timeserve" }?.toString()
}
