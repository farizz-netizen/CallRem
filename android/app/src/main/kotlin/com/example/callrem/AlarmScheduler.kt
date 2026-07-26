package com.example.callrem

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log

class AlarmScheduler(private val context: Context) {
    private val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    fun scheduleAlarm(
        reminderId: String,
        title: String,
        description: String,
        triggerTimeMillis: Long,
        ringtone: String
    ): Boolean {
        Log.i("CallRem_AlarmScheduler", "--> Scheduling setAlarmClock: id=$reminderId, title='$title', triggerTimeMillis=$triggerTimeMillis")
        val requestCode = reminderId.hashCode().let { if (it < 0) -it else it }

        // Activity Intent for direct launch of dedicated AlarmActivity
        val showIntent = Intent(context, AlarmActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT
            putExtra("from_alarm", true)
            putExtra("reminder_id", reminderId)
        }

        val showPendingIntent = PendingIntent.getActivity(
            context,
            requestCode,
            showIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val alarmClockInfo = AlarmManager.AlarmClockInfo(triggerTimeMillis, showPendingIntent)

        // Broadcast PendingIntent fired by AlarmManager
        val broadcastIntent = Intent(context, AlarmReceiver::class.java).apply {
            action = "com.example.callrem.ACTION_ALARM_FIRE"
            putExtra("reminder_id", reminderId)
            putExtra("title", title)
            putExtra("description", description)
            putExtra("ringtone", ringtone)
        }

        val broadcastPendingIntent = PendingIntent.getBroadcast(
            context,
            requestCode,
            broadcastIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                alarmManager.setAlarmClock(alarmClockInfo, broadcastPendingIntent)
            } else {
                alarmManager.setExact(
                    AlarmManager.RTC_WAKEUP,
                    triggerTimeMillis,
                    broadcastPendingIntent
                )
            }
            Log.i("CallRem_AlarmScheduler", "<-- AlarmManager.setAlarmClock SUCCESS for '$title' at $triggerTimeMillis (ID: $reminderId)")
            return true
        } catch (e: Exception) {
            Log.e("CallRem_AlarmScheduler", "!!! Exception scheduling setAlarmClock for ID $reminderId", e)
            return false
        }
    }

    fun cancelAlarm(reminderId: String) {
        Log.i("CallRem_AlarmScheduler", "--> Cancelling alarm for ID: $reminderId")
        val requestCode = reminderId.hashCode().let { if (it < 0) -it else it }
        val intent = Intent(context, AlarmReceiver::class.java).apply {
            action = "com.example.callrem.ACTION_ALARM_FIRE"
        }
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        )

        if (pendingIntent != null) {
            alarmManager.cancel(pendingIntent)
            pendingIntent.cancel()
            Log.i("CallRem_AlarmScheduler", "<-- Cancelled alarm for ID: $reminderId")
        } else {
            Log.i("CallRem_AlarmScheduler", "<-- PendingIntent was null, nothing to cancel for ID: $reminderId")
        }
    }
}
