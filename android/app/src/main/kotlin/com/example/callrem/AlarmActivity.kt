package com.example.callrem

import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.util.Log
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.FlutterActivityLaunchConfigs
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class AlarmActivity : FlutterActivity() {
    private val SCHEDULER_CHANNEL = "com.example.callrem/alarm_scheduler"
    private var alarmReminderId: String? = null
    private var channel: MethodChannel? = null

    override fun getCachedEngineId(): String? {
        return MainApplication.ALARM_ENGINE_ID
    }

    override fun getBackgroundMode(): FlutterActivityLaunchConfigs.BackgroundMode {
        return FlutterActivityLaunchConfigs.BackgroundMode.opaque
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        Log.i("CallRem_AlarmActivity", "===> AlarmActivity.onCreate() CALLED using pre-warmed FlutterEngine!")
        try {
            super.onCreate(savedInstanceState)
            configureWindowFlags()
            extractAlarmPayload(intent)
            Log.i("CallRem_AlarmActivity", "<--- AlarmActivity.onCreate() SUCCESS! alarmReminderId=$alarmReminderId")
        } catch (e: Exception) {
            Log.e("CallRem_AlarmActivity", "!!! Exception in AlarmActivity.onCreate()", e)
        }
    }

    override fun onStart() {
        super.onStart()
        Log.i("CallRem_AlarmActivity", "===> AlarmActivity.onStart() CALLED!")
    }

    override fun onResume() {
        super.onResume()
        Log.i("CallRem_AlarmActivity", "===> AlarmActivity.onResume() CALLED! Activity is now VISIBLE and ACTIVE on screen!")
        triggerFlutterAlarmScreen()
    }

    private fun triggerFlutterAlarmScreen() {
        val payload = alarmReminderId
        if (payload != null && channel != null) {
            Log.i("CallRem_AlarmActivity", "--> Invoking onAlarmTriggered MethodChannel for reminderId: $payload")
            channel?.invokeMethod("onAlarmTriggered", payload)
        }
    }

    override fun onPause() {
        super.onPause()
        Log.i("CallRem_AlarmActivity", "===> AlarmActivity.onPause() CALLED!")
    }

    override fun onStop() {
        super.onStop()
        Log.i("CallRem_AlarmActivity", "===> AlarmActivity.onStop() CALLED!")
    }

    override fun onDestroy() {
        Log.i("CallRem_AlarmActivity", "<=== AlarmActivity.onDestroy() CALLED! Stopping native service & vibration...")
        stopNativeForegroundService()
        super.onDestroy()
    }

    private fun stopNativeForegroundService() {
        try {
            val serviceIntent = Intent(applicationContext, AlarmForegroundService::class.java).apply {
                action = AlarmForegroundService.ACTION_STOP
            }
            applicationContext.startService(serviceIntent)
            Log.i("CallRem_AlarmActivity", "<-- Sent ACTION_STOP to AlarmForegroundService")
        } catch (e: Exception) {
            Log.e("CallRem_AlarmActivity", "!!! Error stopping AlarmForegroundService in onDestroy()", e)
        }
    }

    private fun dismissAndFinish() {
        Log.i("CallRem_AlarmActivity", "<=== dismissAndFinish() CALLED! Stopping native service & finishing AlarmActivity...")
        stopNativeForegroundService()
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                finishAndRemoveTask()
            } else {
                finish()
            }
            Log.i("CallRem_AlarmActivity", "<-- AlarmActivity finish completed successfully.")
        } catch (e: Exception) {
            Log.e("CallRem_AlarmActivity", "!!! Exception finishing AlarmActivity", e)
            finish()
        }
    }

    override fun onNewIntent(intent: Intent) {
        Log.i("CallRem_AlarmActivity", "===> AlarmActivity.onNewIntent() CALLED! Extras=${intent.extras}")
        super.onNewIntent(intent)
        setIntent(intent)
        configureWindowFlags()
        extractAlarmPayload(intent)
        triggerFlutterAlarmScreen()
    }

    private fun configureWindowFlags() {
        Log.i("CallRem_AlarmActivity", "--> Configuring Window & Keyguard flags (showWhenLocked, turnScreenOn)...")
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
            alarmReminderId = intent.getStringExtra("reminder_id")
            Log.i("CallRem_AlarmActivity", "Extracted alarm payload from intent: $alarmReminderId")
        } else {
            Log.i("CallRem_AlarmActivity", "Intent was not from alarm or from_alarm extra was false")
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        Log.i("CallRem_AlarmActivity", "--> Configuring FlutterEngine MethodChannel...")
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SCHEDULER_CHANNEL)
        channel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialAlarmPayload" -> {
                    val payload = alarmReminderId
                    alarmReminderId = null
                    Log.i("CallRem_AlarmActivity", "MethodChannel getInitialAlarmPayload returning: $payload")
                    result.success(payload)
                }
                "stopNativeService" -> {
                    Log.i("CallRem_AlarmActivity", "MethodChannel stopNativeService called")
                    stopNativeForegroundService()
                    result.success(true)
                }
                "dismissAlarmActivity" -> {
                    Log.i("CallRem_AlarmActivity", "MethodChannel dismissAlarmActivity called")
                    dismissAndFinish()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
        triggerFlutterAlarmScreen()
    }
}
