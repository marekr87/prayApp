package marekr.pray.wear

import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.google.android.gms.tasks.Tasks
import com.google.android.gms.wearable.Asset
import com.google.android.gms.wearable.DataEvent
import com.google.android.gms.wearable.DataEventBuffer
import com.google.android.gms.wearable.DataMapItem
import com.google.android.gms.wearable.PutDataRequest
import com.google.android.gms.wearable.Wearable
import com.google.android.gms.wearable.WearableListenerService
import java.io.File
import java.util.UUID
import kotlin.concurrent.thread

/**
 * The connection to the phone: the prayers come from the phone (in its languages), the prayers
 * finished here go to the phone's history (as WatchSession on the Apple Watch).
 */
object WatchSession {
    /** The latest prayers from the phone; null until the phone has sent them */
    var snapshot by mutableStateOf<WearSnapshot?>(null)
        private set
    private var loaded = false

    private fun file(context: Context) = File(context.filesDir, "prayers.bin")

    /** The prayers kept from the last time, then the newest the phone has put in the Data Layer */
    fun start(context: Context) {
        load(context)
        val app = context.applicationContext
        thread {
            runCatching {
                val items = Tasks.await(Wearable.getDataClient(app).dataItems)
                items.filter { it.uri.path == WearSnapshot.PRAYERS_PATH }
                    .forEach { item -> DataMapItem.fromDataItem(item).dataMap.getAsset(WearSnapshot.PRAYERS_ASSET)?.let { take(app, it) } }
                items.release()
            }
        }
    }

    fun load(context: Context) {
        if (loaded) return
        loaded = true
        file(context).takeIf { it.exists() }?.readBytes()?.let { WearSnapshot.decode(it) }?.let { snapshot = it }
    }

    /** Reads the prayers sent by the phone (off the main thread) and keeps them */
    fun take(context: Context, asset: Asset) {
        val stream = runCatching { Tasks.await(Wearable.getDataClient(context).getFdForAsset(asset)).inputStream }.getOrNull() ?: return
        val bytes = stream.use { it.readBytes() }
        val decoded = WearSnapshot.decode(bytes) ?: return
        file(context).writeBytes(bytes)
        snapshot = decoded
        PrayComplicationService.refresh(context)
    }

    /** The finished prayer – the Data Layer delivers it once the phone is near */
    fun sendFinished(context: Context, sessionId: String, startedAt: Long?, finishedAt: Long) {
        // A novena part counts as done here at once, before the phone sends the new day
        snapshot?.let { current ->
            snapshot = current.copy(sections = current.sections.map {
                if (sessionId in it.prayers) it.copy(done = it.done + sessionId) else it
            })
        }
        val request = PutDataRequest.create("${WearSnapshot.FINISHED_PREFIX}${UUID.randomUUID()}")
            .setData(FinishedPrayer(sessionId, startedAt, finishedAt).encode())
            .setUrgent()
        Wearable.getDataClient(context).putDataItem(request)
    }
}

/** The prayers sent by the phone arrive here, also when the watch app is closed */
class WatchListenerService : WearableListenerService() {
    override fun onDataChanged(events: DataEventBuffer) {
        events.filter { it.type == DataEvent.TYPE_CHANGED && it.dataItem.uri.path == WearSnapshot.PRAYERS_PATH }
            .mapNotNull { DataMapItem.fromDataItem(it.dataItem).dataMap.getAsset(WearSnapshot.PRAYERS_ASSET) }
            .lastOrNull()
            ?.let { WatchSession.take(applicationContext, it) }
    }
}
