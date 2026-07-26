package com.example.callrem

import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.util.Log
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val OVERLAY_CHANNEL = "com.example.callrem/overlay"
    private val SCHEDULER_CHANNEL = "com.example.callrem/alarm_scheduler"

    private lateinit var overlayManager: OverlayManager
    private lateinit var alarmScheduler: AlarmScheduler
    private var initialAlarmReminderId: String? = null
    private var channel: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        Log.i("CallRem_MainActivity", "===> MainActivity.onCreate() called! Intent extras=${intent?.extras}")
        super.onCreate(savedInstanceState)
        configureWindowFlags()
        extractAlarmPayload(intent)
    }

    override fun onResume() {
        super.onResume()
        Log.i("CallRem_MainActivity", "===> MainActivity.onResume() called!")
        triggerFlutterAlarmScreen()
    }

    override fun onNewIntent(intent: Intent) {
        Log.i("CallRem_MainActivity", "===> MainActivity.onNewIntent() called! Extras=${intent.extras}")
        super.onNewIntent(intent)
        setIntent(intent)
        configureWindowFlags()
        extractAlarmPayload(intent)
        triggerFlutterAlarmScreen()
    }

    private fun configureWindowFlags() {
        Log.i("CallRem_MainActivity", "--> Configuring Window & Keyguard flags (showWhenLocked, turnScreenOn)...")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
            val keyguardManager = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
            keyguardManager.requestDismissKeyguard(this, null)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                        WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                        WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD or
                        WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
            )
        }
    }

    private fun extractAlarmPayload(intent: Intent?) {
        if (intent != null && intent.getBooleanExtra("from_alarm", false)) {
            initialAlarmReminderId = intent.getStringExtra("reminder_id")
            Log.i("CallRem_MainActivity", "Extracted alarm payload in MainActivity: $initialAlarmReminderId")
        }
    }

    private fun triggerFlutterAlarmScreen() {
        val payload = initialAlarmReminderId
        if (payload != null && channel != null) {
            Log.i("CallRem_MainActivity", "--> Invoking onAlarmTriggered MethodChannel for reminderId: $payload")
            channel?.invokeMethod("onAlarmTriggered", payload)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        overlayManager = OverlayManager(applicationContext)
        alarmScheduler = AlarmScheduler(applicationContext)

        // Overlay Channel
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, OVERLAY_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "checkOverlayPermission" -> result.success(overlayManager.checkPermission())
                "requestOverlayPermission" -> {
                    overlayManager.requestPermission()
                    result.success(true)
                }
                "showOverlay" -> {
                    val title = call.argument<String>("title") ?: ""
                    val description = call.argument<String>("description") ?: ""
                    val category = call.argument<String>("category") ?: ""
                    val success = overlayManager.showOverlay(title, description, category) { action ->
                        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, OVERLAY_CHANNEL).invokeMethod("onOverlayAction", action)
                    }
                    result.success(success)
                }
                "hideOverlay" -> {
                    overlayManager.hideOverlay()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        // Native Alarm Scheduler Channel
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SCHEDULER_CHANNEL)
        channel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "scheduleAlarm" -> {
                    val reminderId = call.argument<String>("reminderId") ?: ""
                    val title = call.argument<String>("title") ?: ""
                    val description = call.argument<String>("description") ?: ""
                    val triggerTimeMillis = (call.argument<Number>("triggerTimeMillis"))?.toLong() ?: 0L
                    val ringtone = call.argument<String>("ringtone") ?: ""

                    Log.i("CallRem_MainActivity", "MethodChannel scheduleAlarm called for '$title' (ID: $reminderId, triggerTime: $triggerTimeMillis)")
                    val success = alarmScheduler.scheduleAlarm(reminderId, title, description, triggerTimeMillis, ringtone)
                    result.success(success)
                }
                "cancelAlarm" -> {
                    val reminderId = call.argument<String>("reminderId") ?: ""
                    Log.i("CallRem_MainActivity", "MethodChannel cancelAlarm called for ID: $reminderId")
                    alarmScheduler.cancelAlarm(reminderId)
                    result.success(true)
                }
                "stopNativeService" -> {
                    Log.i("CallRem_MainActivity", "MethodChannel stopNativeService called")
                    val serviceIntent = Intent(applicationContext, AlarmForegroundService::class.java).apply {
                        action = AlarmForegroundService.ACTION_STOP
                    }
                    applicationContext.startService(serviceIntent)
                    result.success(true)
                }
                "getInitialAlarmPayload" -> {
                    val payload = initialAlarmReminderId
                    initialAlarmReminderId = null
                    Log.i("CallRem_MainActivity", "MethodChannel getInitialAlarmPayload returning: $payload")
                    result.success(payload)
                }
                "dismissAlarmActivity" -> {
                    Log.i("CallRem_MainActivity", "MethodChannel dismissAlarmActivity called")
                    val serviceIntent = Intent(applicationContext, AlarmForegroundService::class.java).apply {
                        action = AlarmForegroundService.ACTION_STOP
                    }
                    applicationContext.startService(serviceIntent)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        triggerFlutterAlarmScreen()
    }
}
