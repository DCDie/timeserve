package com.example.e_stand_assistant

import android.content.Context
import android.net.Uri
import android.util.Log
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
import com.google.android.gms.common.api.ApiException
import com.google.android.gms.common.api.CommonStatusCodes
import com.google.android.gms.tasks.Tasks
import com.google.android.gms.wearable.DataClient
import com.google.android.gms.wearable.DataEvent
import com.google.android.gms.wearable.DataMapItem
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

// Команды часов и состояние для них: docs/WEAR_OS.md.
class WatchBridge(context: Context, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "timeserve/watch")
    private val commands = Uri.parse("wear://*/cmd/")

    // Проверка до вызовов: без неё система может показать уведомление про Play services.
    // applicationContext: клиент от Activity сам показывает диалоги.
    private val client = context.applicationContext.let {
        val status = GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(it)
        if (status == ConnectionResult.SUCCESS) Wearable.getDataClient(it) else null
    }

    private val listener = DataClient.OnDataChangedListener { events ->
        if (events.any { it.type == DataEvent.TYPE_CHANGED }) {
            channel.invokeMethod("commands", null)
        }
    }

    init {
        client?.addListener(listener, commands, DataClient.FILTER_PREFIX)
            ?.addOnFailureListener { log(it) }
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "pending" -> pending(result)
                "done" -> done(call.arguments<List<String>>().orEmpty(), result)
                "state" -> state(call.arguments<String>(), result)
                else -> result.notImplemented()
            }
        }
    }

    fun close() {
        channel.setMethodCallHandler(null)
        client?.removeListener(listener)
    }

    private fun pending(result: MethodChannel.Result) {
        val client = client ?: return result.success(emptyList<String>())
        client.getDataItems(commands, DataClient.FILTER_PREFIX).addOnCompleteListener { task ->
            val found = mutableListOf<String>()
            if (task.isSuccessful) {
                val items = task.result
                try {
                    for (item in items) {
                        // Испорченный элемент не должен прятать остальные.
                        runCatching { DataMapItem.fromDataItem(item).dataMap.getString("cmd") }
                            .onFailure { Log.w("WatchBridge", it) }
                            .getOrNull()?.let { found.add(it) }
                    }
                } finally {
                    items.release()
                }
            } else {
                log(task.exception)
            }
            result.success(found)
        }
    }

    // Не удалилось — придёт снова, Dart узнает id и только подтвердит.
    private fun done(ids: List<String>, result: MethodChannel.Result) {
        val client = client ?: return result.success(null)
        val deletions = ids.map { id ->
            client.deleteDataItems(Uri.parse("wear://*/cmd/${Uri.encode(id)}"))
                .addOnFailureListener { log(it) }
        }
        Tasks.whenAllComplete(deletions).addOnCompleteListener { result.success(null) }
    }

    private fun state(state: String?, result: MethodChannel.Result) {
        val client = client
        if (client == null || state == null) return result.success(null)
        val request = PutDataMapRequest.create("/state")
        request.dataMap.putString("state", state)
        client.putDataItem(request.asPutDataRequest().setUrgent()).addOnCompleteListener { task ->
            val error = task.exception
            log(error)
            // Ошибка заставит Dart отправить состояние снова; без Wearable API слать некуда.
            if (task.isSuccessful ||
                (error as? ApiException)?.statusCode == CommonStatusCodes.API_NOT_CONNECTED
            ) {
                result.success(null)
            } else {
                result.error("state_failed", error?.message, null)
            }
        }
    }

    private fun log(e: Exception?) {
        if (e != null) Log.w("WatchBridge", e.message ?: e.toString())
    }
}
