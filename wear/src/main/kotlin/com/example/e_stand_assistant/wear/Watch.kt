// Общее на процесс хранилище и связь с телефоном через Data Layer.
package com.example.e_stand_assistant.wear

import android.content.Context
import android.net.Uri
import androidx.wear.tiles.TileService
import com.google.android.gms.wearable.DataEvent
import com.google.android.gms.wearable.DataEventBuffer
import com.google.android.gms.wearable.DataItem
import com.google.android.gms.wearable.DataMapItem
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable
import com.google.android.gms.wearable.WearableListenerService
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.update
import java.io.File

object Watch {
    private var instance: WatchStore? = null

    /** Растёт при любом изменении хранилища: по нему перерисовывается экран. */
    val changes = MutableStateFlow(0)

    @Synchronized
    fun store(context: Context): WatchStore =
        instance ?: WatchStore(File(context.filesDir, "watch.json")).also { instance = it }

    fun changed(context: Context) {
        changes.update { it + 1 }
        TileService.getUpdater(context).requestUpdate(TimeTile::class.java)
    }

    /** Новая команда: показать её сразу и поставить в Data Layer. */
    fun send(context: Context, command: Command) {
        changed(context)
        put(context, command)
    }

    // Без Play services задача просто не выполнится: команда останется в очереди.
    private fun put(context: Context, command: Command) {
        val request = PutDataMapRequest.create("/cmd/${command.id}")
        request.dataMap.putString("cmd", command.json)
        Wearable.getDataClient(context).putDataItem(request.asPutDataRequest().setUrgent())
    }

    /** При запуске: снова поставить неподтверждённое и прочитать уже лежащее состояние. */
    fun sync(context: Context) {
        val app = context.applicationContext
        store(app).outbox.forEach { put(app, it) }
        Wearable.getDataClient(app)
            .getDataItems(Uri.Builder().scheme("wear").path("/state").build())
            .addOnSuccessListener { items ->
                items.forEach { receive(app, it) }
                items.release()
            }
    }

    fun receive(context: Context, item: DataItem) {
        if (item.uri.path != "/state") return
        val state = PhoneState.parse(DataMapItem.fromDataItem(item).dataMap.getString("state")) ?: return
        store(context).apply(state)
        changed(context)
    }
}

/** Приходит и при закрытом приложении. */
class StateListenerService : WearableListenerService() {
    override fun onDataChanged(events: DataEventBuffer) {
        events.filter { it.type == DataEvent.TYPE_CHANGED }.forEach { Watch.receive(this, it.dataItem) }
    }
}
