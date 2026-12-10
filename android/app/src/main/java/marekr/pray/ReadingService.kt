package marekr.pray

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat

/**
 * Reading aloud goes on with the screen locked or the app in the background (as on iOS): while the
 * prayer is read, this service keeps the app running and shows what is being read, with a button
 * to stop. Started and stopped by the prayer screen.
 */
class ReadingService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            onStopRequested?.invoke()
            stopSelf()
            return START_NOT_STICKY
        }
        val manager = getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(NotificationChannel(CHANNEL_ID, "Pray", NotificationManager.IMPORTANCE_LOW))
        val open = PendingIntent.getActivity(this, 0,
            Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val stop = PendingIntent.getService(this, 1, Intent(this, ReadingService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(intent?.getStringExtra(EXTRA_PRAYER) ?: "Pray")
            .setContentText(intent?.getStringExtra(EXTRA_STEP))
            .setContentIntent(open)
            .setOngoing(true)
            .setSilent(true)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .addAction(0, intent?.getStringExtra(EXTRA_STOP_LABEL) ?: "Stop", stop)
            .build()
        ServiceCompat.startForeground(this, NOTIFICATION_ID, notification,
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK else 0)
        return START_NOT_STICKY
    }

    companion object {
        private const val CHANNEL_ID = "reading"
        private const val NOTIFICATION_ID = 101
        private const val ACTION_STOP = "marekr.pray.STOP_READING"
        private const val EXTRA_PRAYER = "prayer"
        private const val EXTRA_STEP = "step"
        private const val EXTRA_STOP_LABEL = "stopLabel"

        /** The prayer screen stops reading when the button in the notification is tapped */
        var onStopRequested: (() -> Unit)? = null

        /** Shows (or updates) what is being read */
        fun show(context: Context, prayer: String, step: String, stopLabel: String) {
            val intent = Intent(context, ReadingService::class.java)
                .putExtra(EXTRA_PRAYER, prayer).putExtra(EXTRA_STEP, step).putExtra(EXTRA_STOP_LABEL, stopLabel)
            runCatching { ContextCompat.startForegroundService(context, intent) }
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, ReadingService::class.java))
        }
    }
}
