package com.example.callrem

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.util.Log
import androidx.core.app.NotificationCompat
import java.io.File

class AlarmForegroundService : Service() {
    private var wakeLock: PowerManager.WakeLock? = null
    private var vibrator: Vibrator? = null
    private var mediaPlayer: MediaPlayer? = null

    companion object {
        const val CHANNEL_ID = "callrem_alarm_service_channel_silent"
        const val NOTIFICATION_ID = 9999
        const val ACTION_START = "com.example.callrem.ACTION_START_SERVICE"
        const val ACTION_STOP = "com.example.callrem.ACTION_STOP_SERVICE"
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        Log.i("CallRem_TIMING", "AlarmForegroundService.onCreate() START")
        createNotificationChannel()

        vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val vibratorManager = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
            vibratorManager.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        }

        if (vibrator?.hasVibrator() == false) {
            Log.w("CallRem_ForegroundService", "!!! Device reported no hardware vibrator support!")
        } else {
            Log.i("CallRem_ForegroundService", "<-- Hardware Vibrator initialized successfully.")
        }
        Log.i("CallRem_TIMING", "AlarmForegroundService.onCreate() DONE")
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val tSvc = System.currentTimeMillis()
        val action = intent?.action
        Log.i("CallRem_TIMING", "AlarmForegroundService.onStartCommand() action=$action")
        if (action == ACTION_STOP) {
            Log.i("CallRem_ForegroundService", "<== Action STOP received, stopping foreground service & canceling all audio/vibration/wakelock")
            stopRingingAndSelf()
            return START_NOT_STICKY
        }

        val reminderId = intent?.getStringExtra("reminder_id") ?: ""
        val title = intent?.getStringExtra("title") ?: "Incoming Reminder"
        val description = intent?.getStringExtra("description") ?: "CallRem Reminder"
        val ringtone = intent?.getStringExtra("ringtone") ?: "Default"

        Log.i("CallRem_ForegroundService", "--> Service processing alarm: reminderId=$reminderId, title='$title', ringtone='$ringtone'")
        acquireWakeLock()
        Log.i("CallRem_TIMING", "[t+${System.currentTimeMillis()-tSvc}ms] FgSvc: acquireWakeLock done")
        startNativeVibration()
        Log.i("CallRem_TIMING", "[t+${System.currentTimeMillis()-tSvc}ms] FgSvc: startNativeVibration done")
        startNativeRingtone(ringtone)
        Log.i("CallRem_TIMING", "[t+${System.currentTimeMillis()-tSvc}ms] FgSvc: startNativeRingtone done")
        startForegroundServiceNotification(reminderId, title, description)
        Log.i("CallRem_TIMING", "[t+${System.currentTimeMillis()-tSvc}ms] FgSvc: startForeground done")

        return START_STICKY
    }

    private fun acquireWakeLock() {
        try {
            if (wakeLock == null) {
                Log.i("CallRem_ForegroundService", "--> Acquiring WakeLock (30s timeout)...")
                val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
                wakeLock = powerManager.newWakeLock(
                    PowerManager.PARTIAL_WAKE_LOCK or PowerManager.ACQUIRE_CAUSES_WAKEUP,
                    "CallRem:AlarmServiceWakeLock"
                )
                wakeLock?.acquire(30 * 1000L) // 30 seconds max timeout
                Log.i("CallRem_ForegroundService", "<-- WakeLock acquired SUCCESS!")
            } else {
                Log.i("CallRem_ForegroundService", "WakeLock is already held.")
            }
        } catch (e: Exception) {
            Log.e("CallRem_ForegroundService", "!!! Error acquiring WakeLock", e)
        }
    }

    private fun startNativeVibration() {
        try {
            Log.i("CallRem_ForegroundService", "--> Starting Android Vibrator/VibratorManager continuous repeating vibration with USAGE_ALARM...")
            val timings = longArrayOf(0, 500, 500, 1000)

            val audioAttributes = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val effect = if (vibrator?.hasAmplitudeControl() == true) {
                    val amplitudes = intArrayOf(0, 255, 0, 255)
                    VibrationEffect.createWaveform(timings, amplitudes, 0)
                } else {
                    VibrationEffect.createWaveform(timings, 0)
                }
                vibrator?.vibrate(effect, audioAttributes)
            } else {
                @Suppress("DEPRECATION")
                vibrator?.vibrate(timings, 0)
            }
            Log.i("CallRem_ForegroundService", "<-- Native continuous repeating vibration started SUCCESS!")
        } catch (e: Exception) {
            Log.e("CallRem_ForegroundService", "!!! Error starting native vibration", e)
        }
    }

    private fun startNativeRingtone(ringtoneName: String) {
        Log.i("CallRem_ForegroundService", "--> Selected ringtone parameter: '$ringtoneName'")
        try {
            if (mediaPlayer == null) {
                mediaPlayer = MediaPlayer().apply {
                    setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_ALARM)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build()
                    )
                    isLooping = true
                }

                var success = false
                val trimmed = ringtoneName.trim()

                // Case 1: Custom URI (content:// or file://) or absolute file path (/storage/...)
                if (trimmed.startsWith("content://") || trimmed.startsWith("file://") || trimmed.startsWith("/")) {
                    try {
                        if (trimmed.startsWith("/")) {
                            val file = File(trimmed)
                            if (file.exists()) {
                                Log.i("CallRem_ForegroundService", "--> Retrieved ringtone as local File path: ${file.absolutePath}")
                                mediaPlayer?.setDataSource(file.absolutePath)
                                Log.i("CallRem_ForegroundService", "<-- Actual File path passed to MediaPlayer: ${file.absolutePath}")
                                success = true
                            } else {
                                Log.w("CallRem_ForegroundService", "!!! Local ringtone file does not exist: $trimmed")
                            }
                        } else {
                            val uri = Uri.parse(trimmed)
                            Log.i("CallRem_ForegroundService", "--> Retrieved ringtone as custom URI: $uri")
                            mediaPlayer?.setDataSource(applicationContext, uri)
                            Log.i("CallRem_ForegroundService", "<-- Actual URI passed to MediaPlayer: $uri")
                            success = true
                        }
                    } catch (e: Exception) {
                        Log.w("CallRem_ForegroundService", "!!! Custom ringtone URI/path '$trimmed' inaccessible: ${e.message}")
                    }
                }

                // Case 2: Match by System Ringtone Title via RingtoneManager
                if (!success && trimmed.isNotEmpty() && !trimmed.equals("Default", ignoreCase = true)) {
                    try {
                        val ringtoneManager = RingtoneManager(applicationContext).apply {
                            setType(RingtoneManager.TYPE_ALARM or RingtoneManager.TYPE_RINGTONE)
                        }
                        val cursor = ringtoneManager.cursor
                        while (cursor.moveToNext()) {
                            val title = cursor.getString(RingtoneManager.TITLE_COLUMN_INDEX)
                            if (title.equals(trimmed, ignoreCase = true)) {
                                val uri = ringtoneManager.getRingtoneUri(cursor.position)
                                Log.i("CallRem_ForegroundService", "--> Matched System Ringtone Title '$trimmed' to URI: $uri")
                                mediaPlayer?.setDataSource(applicationContext, uri)
                                Log.i("CallRem_ForegroundService", "<-- Actual System Ringtone URI passed to MediaPlayer: $uri")
                                success = true
                                break
                            }
                        }
                    } catch (e: Exception) {
                        Log.w("CallRem_ForegroundService", "!!! Error searching RingtoneManager for '$trimmed': ${e.message}")
                    }
                }

                // Case 3: Check bundled Asset ringtone (e.g. "Aurora", "Calm Bells", "Chime", "Digital Tone", "Dreamy", "Echo")
                if (!success && trimmed.isNotEmpty() && !trimmed.equals("Default", ignoreCase = true)) {
                    val formatted = trimmed.lowercase().replace(" ", "_")
                    val assetExtensions = arrayOf(".mp3", ".wav", ".ogg", ".m4a")
                    for (ext in assetExtensions) {
                        val assetPath = "flutter_assets/assets/audio/$formatted$ext"
                        try {
                            val afd = applicationContext.assets.openFd(assetPath)
                            mediaPlayer?.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
                            afd.close()
                            Log.i("CallRem_ForegroundService", "<-- Actual Asset Descriptor passed to MediaPlayer: '$assetPath'")
                            success = true
                            break
                        } catch (ignored: Exception) {
                        }
                    }
                    if (!success) {
                        Log.w("CallRem_ForegroundService", "!!! Bundled asset for '$trimmed' missing/inaccessible.")
                    }
                }

                // Case 4: Fallback to System Default Alarm Ringtone ONLY if custom/system title/asset was not found
                if (!success) {
                    val defaultUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                        ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
                    Log.i("CallRem_ForegroundService", "--> Using System Default Alarm Ringtone URI as fallback: $defaultUri")
                    mediaPlayer?.setDataSource(applicationContext, defaultUri)
                    Log.i("CallRem_ForegroundService", "<-- Actual URI passed to MediaPlayer: $defaultUri")
                }

                val tPrepare = System.currentTimeMillis()
                mediaPlayer?.prepare()
                Log.i("CallRem_TIMING", "MediaPlayer.prepare() took ${System.currentTimeMillis()-tPrepare}ms")
                mediaPlayer?.start()
                Log.i("CallRem_ForegroundService", "<-- Ringtone audio started playing successfully!")
            }
        } catch (e: Exception) {
            Log.e("CallRem_ForegroundService", "!!! Exception during startNativeRingtone()", e)
        }
    }

    private fun startForegroundServiceNotification(reminderId: String, title: String, description: String) {
        Log.i("CallRem_ForegroundService", "--> Starting Silent Foreground Notification for ID: $reminderId")
        val activityIntent = Intent(this, AlarmActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT
            putExtra("from_alarm", true)
            putExtra("reminder_id", reminderId)
        }

        val pendingIntent = PendingIntent.getActivity(
            this,
            reminderId.hashCode().let { if (it < 0) -it else it },
            activityIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notification: Notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle(title)
            .setContentText(description)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setPriority(NotificationCompat.PRIORITY_MIN)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setContentIntent(pendingIntent)
            .setOngoing(true)
            .setSilent(true)
            .build()

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                    startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
                } else {
                    startForeground(NOTIFICATION_ID, notification)
                }
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
            Log.i("CallRem_ForegroundService", "<-- Silent startForeground SUCCESS for notification ID: $NOTIFICATION_ID")
        } catch (e: Exception) {
            Log.e("CallRem_ForegroundService", "!!! Exception in startForeground()", e)
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Alarm Silent Background Channel",
                NotificationManager.IMPORTANCE_MIN
            ).apply {
                description = "Silent background channel for alarm foreground service"
                setShowBadge(false)
                lockscreenVisibility = Notification.VISIBILITY_SECRET
            }

            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.createNotificationChannel(channel)
            Log.i("CallRem_ForegroundService", "Silent NotificationChannel '$CHANNEL_ID' initialized")
        }
    }

    private fun stopRingingAndSelf() {
        // 1. Stop Native Audio MediaPlayer
        try {
            if (mediaPlayer?.isPlaying == true) {
                mediaPlayer?.stop()
            }
            mediaPlayer?.release()
            mediaPlayer = null
            Log.i("CallRem_ForegroundService", "<-- Native Audio MediaPlayer stopped and released")
        } catch (e: Exception) {
            Log.e("CallRem_ForegroundService", "!!! Error stopping native audio player", e)
        }

        // 2. Cancel Native Vibration
        try {
            vibrator?.cancel()
            Log.i("CallRem_ForegroundService", "<-- Native Vibrator cancelled successfully")
        } catch (e: Exception) {
            Log.e("CallRem_ForegroundService", "!!! Error cancelling native vibrator", e)
        }

        // 3. Release WakeLock
        try {
            if (wakeLock?.isHeld == true) {
                wakeLock?.release()
                Log.i("CallRem_ForegroundService", "<-- WakeLock released successfully")
            }
        } catch (e: Exception) {
            Log.e("CallRem_ForegroundService", "!!! Error releasing WakeLock", e)
        }
        wakeLock = null

        // 4. Cancel Notification & Stop Foreground
        try {
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.cancel(NOTIFICATION_ID)
            stopForeground(true)
        } catch (e: Exception) {
            Log.e("CallRem_ForegroundService", "!!! Error stopping foreground notification", e)
        }

        stopSelf()
        Log.i("CallRem_ForegroundService", "<=== AlarmForegroundService completely stopped")
    }

    override fun onDestroy() {
        Log.i("CallRem_ForegroundService", "===> AlarmForegroundService.onDestroy() called")
        stopRingingAndSelf()
        super.onDestroy()
    }
}
