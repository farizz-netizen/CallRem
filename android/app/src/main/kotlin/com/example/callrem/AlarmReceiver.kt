package com.example.callrem

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log

class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val reminderId = intent.getStringExtra("reminder_id")
        val title = intent.getStringExtra("title") ?: "Incoming Reminder"
        val description = intent.getStringExtra("description") ?: ""
        val ringtone = intent.getStringExtra("ringtone") ?: "Default"

        Log.i("CallRem_AlarmReceiver", "===> AlarmReceiver.onReceive() TRIGGERED! Action=${intent.action}, reminderId=$reminderId, title='$title', ringtone='$ringtone'")

        if (reminderId == null) {
            Log.e("CallRem_AlarmReceiver", "!!! reminder_id extra is NULL in onReceive()! Stopping receiver processing.")
            return
        }

        // 1. Start Native Foreground Service (Silent background channel with native ringtone + vibration + WakeLock)
        Log.i("CallRem_AlarmReceiver", "--> Starting AlarmForegroundService for ID: $reminderId...")
        val serviceIntent = Intent(context, AlarmForegroundService::class.java).apply {
            action = AlarmForegroundService.ACTION_START
            putExtra("reminder_id", reminderId)
            putExtra("title", title)
            putExtra("description", description)
            putExtra("ringtone", ringtone)
        }

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(serviceIntent)
            } else {
                context.startService(serviceIntent)
            }
            Log.i("CallRem_AlarmReceiver", "<-- AlarmForegroundService start requested successfully")
        } catch (e: Exception) {
            Log.e("CallRem_AlarmReceiver", "!!! Exception starting AlarmForegroundService", e)
        }

        // 2. Direct AlarmActivity Launch with NEW_TASK flag (Exempt from Background Activity Restrictions via setAlarmClock)
        val activityIntent = Intent(context, AlarmActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT
            putExtra("from_alarm", true)
            putExtra("reminder_id", reminderId)
        }

        Log.i("CallRem_AlarmReceiver", "--> BEFORE calling startActivity(AlarmActivity) with flags=${activityIntent.flags}...")
        try {
            context.startActivity(activityIntent)
            Log.i("CallRem_AlarmReceiver", "<-- AFTER calling startActivity(AlarmActivity) SUCCESSFUL!")
        } catch (e: Exception) {
            Log.e("CallRem_AlarmReceiver", "!!! Exception during startActivity(AlarmActivity)", e)
        }
    }
}
