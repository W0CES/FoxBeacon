package com.meshcentral.htcommander

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import io.flutter.plugin.common.MethodChannel

/** Explicit, non-restarting connected-device foreground service for an armed hunt. */
class FoxHuntService : Service() {
    companion object {
        private const val CHANNEL = "fox_beacon_hunt"
        private const val NOTIFICATION = 7001
        private const val STOP = "org.foxbeacon.app.STOP_HUNT"
        private var pending: MethodChannel.Result? = null
        private var instance: FoxHuntService? = null
        var requestDartStop: ((String) -> Unit)? = null
        var emergencyDisconnect: (() -> Unit)? = null

        fun start(context: Context, result: MethodChannel.Result) {
            if (instance != null || pending != null) {
                result.error("BUSY", "Previous hunt service is still stopping", null)
                return
            }
            pending = result
            try {
                val intent = Intent(context, FoxHuntService::class.java)
                if (Build.VERSION.SDK_INT >= 26) context.startForegroundService(intent)
                else context.startService(intent)
            } catch (e: Exception) {
                pending = null
                result.error("START_FAILED", e.message, null)
            }
        }
        fun heartbeat(status: String): Boolean {
            val service = instance ?: return false
            if (service.stopping) return false
            if (!service.notificationsVisible()) { service.failClosed("Stopped - hunt notifications disabled"); return false }
            service.lastBeat = SystemClock.elapsedRealtime()
            if (service.status != status) {
                service.status = status
                service.getSystemService(NotificationManager::class.java).notify(NOTIFICATION, service.notification())
            }
            return true
        }
        fun stop() {
            pending?.error("CANCELLED", "Hunt cancelled before service started", null)
            pending = null
            instance?.finishAfterCancel()
        }
        fun abort(reason: String) {
            val service = instance
            if (service != null) service.failClosed(reason)
            else stop()
        }
    }

    private val handler = Handler(Looper.getMainLooper())
    private var wakeLock: PowerManager.WakeLock? = null
    private var lastBeat = 0L
    private var status = "Preparing hunt"
    private var stopping = false
    private var normal = false
    private val watchdog = object : Runnable {
        override fun run() {
            if (stopping) return
            if (SystemClock.elapsedRealtime() - lastBeat > 15000) {
                failClosed("Stopped - hunt watchdog expired")
                return
            }
            handler.postDelayed(this, 2000)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun notificationsVisible(): Boolean {
        val manager = getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= 24 && !manager.areNotificationsEnabled()) return false
        if (Build.VERSION.SDK_INT >= 26 && manager.getNotificationChannel(CHANNEL)?.importance == NotificationManager.IMPORTANCE_NONE) return false
        return true
    }

    private fun notification(): Notification {
        val open = PendingIntent.getActivity(this, 1, Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val stop = PendingIntent.getService(this, 2, Intent(this, FoxHuntService::class.java).setAction(STOP), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL) else Notification.Builder(this)
        builder.setSmallIcon(R.drawable.fox_beacon_notification)
            .setContentTitle("Fox Beacon - hunt active")
            .setContentText(status)
            .setContentIntent(open)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .addAction(Notification.Action.Builder(R.drawable.fox_beacon_notification, "STOP", stop).build())
        if (Build.VERSION.SDK_INT >= 31) builder.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
        return builder.build()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == STOP && instance === this) {
            requestStop("Stopped from notification")
            return START_NOT_STICKY
        }
        if (instance === this) return START_NOT_STICKY
        val result = pending
        pending = null
        try {
            if (Build.VERSION.SDK_INT >= 26) {
                getSystemService(NotificationManager::class.java).createNotificationChannel(NotificationChannel(CHANNEL, "Active fox hunts", NotificationManager.IMPORTANCE_LOW))
            }
            if (Build.VERSION.SDK_INT >= 29) startForeground(NOTIFICATION, notification(), ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE)
            else startForeground(NOTIFICATION, notification())
            instance = this
            if (!notificationsVisible()) throw IllegalStateException("Enable Fox Beacon hunt notifications")
            if (result == null || intent?.action == STOP) {
                finishNormally()
                return START_NOT_STICKY
            }
            wakeLock = getSystemService(PowerManager::class.java).newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "FoxBeacon:Hunt").apply {
                setReferenceCounted(false)
                acquire()
            }
            lastBeat = SystemClock.elapsedRealtime()
            handler.postDelayed(watchdog, 2000)
            result.success(true)
        } catch (e: Exception) {
            result?.error("SERVICE_FAILED", e.message, null)
            finishNormally()
        }
        return START_NOT_STICKY
    }

    private fun requestStop(reason: String) {
        if (stopping) return
        stopping = true
        status = "Stopping hunt"
        getSystemService(NotificationManager::class.java).notify(NOTIFICATION, notification())
        requestDartStop?.invoke(reason)
        // If Flutter cannot acknowledge, close the Bluetooth transport too.
        handler.postDelayed({ if (!normal) failClosed(reason) }, 3000)
    }

    private fun failClosed(reason: String) {
        stopping = true
        emergencyDisconnect?.invoke()
        requestDartStop?.invoke(reason)
        finishNormally()
    }

    // Keep the CPU awake briefly while the existing radio engine handles cancel.
    private fun finishAfterCancel() {
        if (normal) return
        normal = true
        stopping = true
        handler.removeCallbacksAndMessages(null)
        handler.postDelayed({ finishNormally() }, 1500)
    }
    private fun finishNormally() {
        normal = true
        stopping = true
        handler.removeCallbacksAndMessages(null)
        if (wakeLock?.isHeld == true) wakeLock?.release()
        wakeLock = null
        if (Build.VERSION.SDK_INT >= 24) { stopForeground(STOP_FOREGROUND_REMOVE) } else { @Suppress("DEPRECATION") stopForeground(true) }
        stopSelf()
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        failClosed("Stopped - app removed from recents")
        super.onTaskRemoved(rootIntent)
    }
    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        if (!normal) {
            emergencyDisconnect?.invoke()
            requestDartStop?.invoke("Stopped - background service ended")
        }
        if (wakeLock?.isHeld == true) wakeLock?.release()
        if (instance === this) instance = null
        super.onDestroy()
    }
}
