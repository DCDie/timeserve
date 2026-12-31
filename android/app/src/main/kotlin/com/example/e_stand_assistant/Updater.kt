package com.example.e_stand_assistant

import android.app.Activity
import android.app.PendingIntent
import android.content.ActivityNotFoundException
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.Log
import android.widget.Toast
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.io.InputStream
import java.io.OutputStream
import java.math.BigInteger
import java.net.HttpURLConnection
import java.net.URL
import java.security.DigestOutputStream
import java.security.MessageDigest
import kotlin.concurrent.thread
import org.json.JSONObject

// Самообновление из релизов GitHub: подпись та же, чужой APK система не поставит.
object Updater {
    private const val API = "https://api.github.com/repos/DCDie/timeserve/releases/latest"
    private const val PROTOCOL = "https"
    private const val HOST = "github.com"
    // Без токена GitHub даёт 60 запросов в час с одного IP.
    private const val EVERY_MS = 15 * 60 * 1000L
    private const val MAX_BYTES = 60 shl 20

    private val main = Handler(Looper.getMainLooper())

    // Поля ниже меняются только на главном потоке.
    private var shown: Activity? = null // не null, пока приложение на экране
    private var pending: MethodChannel.Result? = null // идущее «Обновить»
    private var waiting: Activity? = null // ушли из неё в настройки за разрешением

    private class Release(val version: String, val json: JSONObject)

    // force — кнопка «Проверить обновления»: без паузы и с ошибкой, если проверить не вышло.
    fun check(activity: Activity, force: Boolean, result: MethodChannel.Result) {
        val context = activity.applicationContext
        val prefs = context.getSharedPreferences("update", Context.MODE_PRIVATE)
        val since = System.currentTimeMillis() - prefs.getLong("checked", 0)
        if (!force && since in 0 until EVERY_MS) return result.success(null)
        thread {
            var failure: Exception? = null
            val version = try {
                val release = latest()
                if (newer(release.version, ownVersion(context))) {
                    release.version
                } else {
                    // Время запоминаем, только когда обновлять нечего: найденное
                    // после перезапуска нужно предложить сразу.
                    prefs.edit().putLong("checked", System.currentTimeMillis()).apply()
                    null
                }
            } catch (e: Exception) {
                Log.w("Updater", e)
                failure = e
                null
            }
            main.post {
                val error = failure
                if (force && error != null) {
                    result.error("check_failed", error.message, null)
                } else {
                    result.success(version)
                }
            }
        }
    }

    // Кнопка «Обновить».
    fun update(activity: Activity, result: MethodChannel.Result) {
        if (pending != null) return result.success(false)
        pending = result
        if (Build.VERSION.SDK_INT >= 26 && !activity.packageManager.canRequestPackageInstalls()) {
            waiting = activity
            try {
                activity.startActivity(
                    Intent(
                        Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                        Uri.parse("package:${activity.packageName}"),
                    ),
                )
            } catch (e: ActivityNotFoundException) {
                waiting = null
                fail(activity.applicationContext, e)
            }
        } else {
            download(activity.applicationContext)
        }
    }

    fun resumed(activity: Activity) {
        shown = activity
        if (waiting == null) return
        waiting = null
        if (Build.VERSION.SDK_INT >= 26 && activity.packageManager.canRequestPackageInstalls()) {
            download(activity.applicationContext)
        } else {
            finish(false)
        }
    }

    fun paused(activity: Activity) {
        if (shown === activity) shown = null
    }

    fun destroyed(activity: Activity) {
        if (waiting !== activity) return
        waiting = null
        finish(false)
    }

    private fun finish(committed: Boolean) {
        pending?.success(committed)
        pending = null
    }

    private fun fail(context: Context, e: Exception) {
        Log.w("Updater", e)
        toastFailed(context)
        pending?.error("update_failed", e.message, null)
        pending = null
    }

    private fun toastFailed(context: Context) =
        Toast.makeText(context, "Не удалось обновить. Попробуйте позже", Toast.LENGTH_LONG).show()

    private fun download(context: Context) {
        thread {
            val apk = File(context.cacheDir, "update.apk")
            try {
                fetch(context, apk)
                install(context, apk)
                main.post { finish(true) }
            } catch (e: Exception) {
                main.post { fail(context, e) }
            } finally {
                apk.delete()
            }
        }
    }

    private fun latest(): Release {
        val body = ByteArrayOutputStream()
        get(API, body)
        val json = JSONObject(body.toString("UTF-8"))
        val version = json.getString("tag_name").removePrefix("v")
        if (!version.matches(Regex("[0-9]+(\\.[0-9]+)*"))) throw IOException("bad tag $version")
        return Release(version, json)
    }

    private fun fetch(context: Context, apk: File) {
        val assets = latest().json.getJSONArray("assets")
        val byName = (0 until assets.length()).map { assets.getJSONObject(it) }
            .associateBy { it.getString("name") }
        val asset = Build.SUPPORTED_ABIS.firstNotNullOfOrNull { byName["timeserve-$it.apk"] }
            ?: throw IOException("no APK for this device")
        val url = URL(asset.getString("browser_download_url"))
        if (url.protocol != PROTOCOL || url.host != HOST) throw IOException("unexpected URL $url")
        val sha = MessageDigest.getInstance("SHA-256")
        DigestOutputStream(apk.outputStream(), sha).use { get(url.toString(), it) }
        val digest = asset.optString("digest")
        if (digest.startsWith("sha256:") &&
            !digest.substring(7).equals("%064x".format(BigInteger(1, sha.digest())), ignoreCase = true)
        ) {
            throw IOException("digest mismatch")
        }
        // Релиз с APK не новее нашего ставился бы по кругу.
        val info = context.packageManager.getPackageArchiveInfo(apk.path, 0)
        if (info == null || info.packageName != context.packageName ||
            !newer(info.versionName ?: "", ownVersion(context))
        ) {
            throw IOException("wrong APK")
        }
    }

    private fun ownVersion(context: Context): String =
        context.packageManager.getPackageInfo(context.packageName, 0).versionName ?: ""

    // По числам, а не по строкам: 1.0.10 новее 1.0.9.
    private fun newer(a: String, b: String): Boolean {
        val x = a.split(".")
        val y = b.split(".")
        for (i in 0 until maxOf(x.size, y.size)) {
            val p = x.getOrNull(i)?.toLongOrNull() ?: 0
            val q = y.getOrNull(i)?.toLongOrNull() ?: 0
            if (p != q) return p > q
        }
        return false
    }

    private fun get(url: String, out: OutputStream) {
        val connection = URL(url).openConnection() as HttpURLConnection
        connection.connectTimeout = 15000
        connection.readTimeout = 15000
        connection.setRequestProperty("User-Agent", "timeserve-app")
        try {
            if (connection.responseCode != 200) throw IOException("HTTP ${connection.responseCode}")
            connection.inputStream.use { copy(it, out) }
        } finally {
            connection.disconnect()
        }
    }

    private fun copy(input: InputStream, out: OutputStream) {
        val buffer = ByteArray(8192)
        var total = 0
        while (true) {
            val n = input.read(buffer)
            if (n < 0) return
            total += n
            if (total > MAX_BYTES) throw IOException("too big")
            out.write(buffer, 0, n)
        }
    }

    private fun install(context: Context, apk: File) {
        val installer = context.packageManager.packageInstaller
        // Повторное нажатие (и прошлый запуск) не должны копить сессии.
        installer.mySessions.forEach { runCatching { installer.abandonSession(it.sessionId) } }
        val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL)
        params.setAppPackageName(context.packageName)
        if (Build.VERSION.SDK_INT >= 31) {
            params.setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED)
        }
        val id = installer.createSession(params)
        installer.openSession(id).use { session ->
            apk.inputStream().use { input ->
                session.openWrite("app.apk", 0, apk.length()).use { out ->
                    copy(input, out)
                    session.fsync(out)
                }
            }
            val status = PendingIntent.getBroadcast(
                context,
                id,
                Intent(context, Receiver::class.java),
                PendingIntent.FLAG_UPDATE_CURRENT or
                    (if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0),
            )
            session.commit(status.intentSender)
        }
    }

    class Receiver : BroadcastReceiver() {
        @Suppress("DEPRECATION")
        override fun onReceive(context: Context, intent: Intent) {
            when (intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)) {
                PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                    // Если приложение не на экране, пользователь нажмёт «Обновить» ещё раз.
                    val confirm = intent.getParcelableExtra<Intent>(Intent.EXTRA_INTENT) ?: return
                    shown?.startActivity(confirm)
                }
                PackageInstaller.STATUS_SUCCESS, PackageInstaller.STATUS_FAILURE_ABORTED -> {}
                else -> toastFailed(context)
            }
        }
    }
}
