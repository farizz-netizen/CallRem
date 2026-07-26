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
    private var isFlutterReady: Boolean = false

    override fun getCachedEngineId(): String? {
        return null
    }

    override fun getBackgroundMode(): FlutterActivityLaunchConfigs.BackgroundMode {
        return FlutterActivityLaunchConfigs.BackgroundMode.opaque
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        Log.i("CallRem_AlarmActivity", "====> [LOG:Native] AlarmActivity.onCreate() CALLED")
        try {
            super.onCreate(savedInstanceState)
            Log.i("CallRem_AlarmActivity", "====> [LOG:Native] AlarmActivity: super.onCreate() completed.")
            configureWindowFlags()
            extractAlarmPayload(intent)
        } catch (e: Throwable) {
            Log.e("CallRem_AlarmActivity", "====> [LOG:Native:EXCEPTION] FATAL ERROR in AlarmActivity.onCreate(): ${e.message}", e)
            Log.e("CallRem_AlarmActivity", "====> [LOG:Native:STACKTRACE] Call stack for onCreate exception:\n${Log.getStackTraceString(e)}")
            finishAndRemoveTask()
        }
    }

    override fun onStart() {
        Log.i("CallRem_AlarmActivity", "====> [LOG:Native] AlarmActivity.onStart() CALLED")
        try {
            super.onStart()
            Log.i("CallRem_AlarmActivity", "====> [LOG:Native] AlarmActivity: super.onStart() completed.")
        } catch (e: Throwable) {
            Log.e("CallRem_AlarmActivity", "====> [LOG:Native:EXCEPTION] FATAL ERROR in AlarmActivity.onStart(): ${e.message}", e)
        }
    }

    override fun onResume() {
        Log.i("CallRem_AlarmActivity", "====> [LOG:Native] AlarmActivity.onResume() CALLED")
        try {
            super.onResume()
            Log.i("CallRem_AlarmActivity", "====> [LOG:Native] AlarmActivity: super.onResume() completed.")
            deliverAlarmPayloadIfReady()
        } catch (e: Throwable) {
            Log.e("CallRem_AlarmActivity", "====> [LOG:Native:EXCEPTION] FATAL ERROR in AlarmActivity.onResume(): ${e.message}", e)
        }
    }

    private fun deliverAlarmPayloadIfReady() {
        val payload = alarmReminderId
        Log.i("CallRem_AlarmActivity", "====> [LOG:Native] deliverAlarmPayloadIfReady() check: payload=$payload, channelReady=${channel != null}")
        if (payload != null && channel != null) {
            val keyguardManager = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
            val isLocked = keyguardManager.isKeyguardLocked
            val payloadMap = mapOf(
                "reminderId" to payload,
                "isLocked" to isLocked
            )
            Log.i("CallRem_AlarmActivity", "====> [LOG:Native] Invoking MethodChannel 'onAlarmTriggered' with payload: $payloadMap")
            channel?.invokeMethod("onAlarmTriggered", payloadMap)
        } else {
            Log.i("CallRem_AlarmActivity", "====> [LOG:Native] deliverAlarmPayloadIfReady pending: payload=$payload, channelReady=${channel != null}")
        }
    }

    override fun onPause() {
        Log.i("CallRem_AlarmActivity", "====> [LOG:Native] AlarmActivity.onPause() CALLED. Stack trace:\n${Log.getStackTraceString(Exception("onPause caller stack"))}")
        try {
            super.onPause()
            Log.i("CallRem_AlarmActivity", "====> [LOG:Native] AlarmActivity: super.onPause() completed.")
        } catch (e: Throwable) {
            Log.e("CallRem_AlarmActivity", "====> [LOG:Native:EXCEPTION] ERROR in AlarmActivity.onPause(): ${e.message}", e)
        }
    }

    override fun onStop() {
        Log.i("CallRem_AlarmActivity", "====> [LOG:Native] AlarmActivity.onStop() CALLED. Stack trace:\n${Log.getStackTraceString(Exception("onStop caller stack"))}")
        try {
            super.onStop()
            Log.i("CallRem_AlarmActivity", "====> [LOG:Native] AlarmActivity: super.onStop() completed.")
        } catch (e: Throwable) {
            Log.e("CallRem_AlarmActivity", "====> [LOG:Native:EXCEPTION] ERROR in AlarmActivity.onStop(): ${e.message}", e)
        }
    }

    override fun onDestroy() {
        Log.i("CallRem_AlarmActivity", "====> [LOG:Native] AlarmActivity.onDestroy() CALLED. Stack trace:\n${Log.getStackTraceString(Exception("onDestroy caller stack"))}")
        super.onDestroy()
        channel?.setMethodCallHandler(null)
    }

    private fun stopNativeForegroundService() {
        try {
            val serviceIntent = Intent(applicationContext, AlarmForegroundService::class.java).apply {
                action = AlarmForegroundService.ACTION_STOP
            }
            applicationContext.startService(serviceIntent)
            Log.i("CallRem_AlarmActivity", "====> [LOG:Native] Sent ACTION_STOP to AlarmForegroundService")
        } catch (e: Exception) {
            Log.e("CallRem_AlarmActivity", "====> [LOG:Native:EXCEPTION] Error stopping AlarmForegroundService", e)
        }
    }

    private fun dismissAndFinish() {
        Log.i("CallRem_AlarmActivity", "====> [LOG:Native] dismissAndFinish() CALLED! Caller stack:\n${Log.getStackTraceString(Exception("dismissAndFinish caller stack"))}")
        stopNativeForegroundService()
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                finishAndRemoveTask()
            } else {
                finish()
            }
            Log.i("CallRem_AlarmActivity", "====> [LOG:Native] AlarmActivity finish command issued.")
        } catch (e: Exception) {
            Log.e("CallRem_AlarmActivity", "====> [LOG:Native:EXCEPTION] Exception finishing AlarmActivity", e)
            finish()
        }
    }

    override fun finish() {
        Log.i("CallRem_AlarmActivity", "====> [LOG:Native] AlarmActivity.finish() INVOKED! Stack trace:\n${Log.getStackTraceString(Exception("finish caller stack"))}")
        super.finish()
    }

    override fun finishAndRemoveTask() {
        Log.i("CallRem_AlarmActivity", "====> [LOG:Native] AlarmActivity.finishAndRemoveTask() INVOKED! Stack trace:\n${Log.getStackTraceString(Exception("finishAndRemoveTask caller stack"))}")
        super.finishAndRemoveTask()
    }

    override fun onNewIntent(intent: Intent) {
        Log.i("CallRem_AlarmActivity", "====> [LOG:Native] AlarmActivity.onNewIntent() CALLED! Extras=${intent.extras}")
        super.onNewIntent(intent)
        setIntent(intent)
        configureWindowFlags()
        extractAlarmPayload(intent)
        deliverAlarmPayloadIfReady()
    }

    private fun configureWindowFlags() {
        Log.i("CallRem_AlarmActivity", "====> [LOG:Native] Configuring Window & Keyguard flags (showWhenLocked, turnScreenOn)...")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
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
            Log.i("CallRem_AlarmActivity", "====> [LOG:Native] Extracted alarm payload from intent: $alarmReminderId")
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        Log.i("CallRem_AlarmActivity", "====> [LOG:Native] AlarmActivity.configureFlutterEngine() CALLED")
        try {
            super.configureFlutterEngine(flutterEngine)
            Log.i("CallRem_AlarmActivity", "====> [LOG:Native] super.configureFlutterEngine() completed.")
        } catch (e: Throwable) {
            Log.e("CallRem_AlarmActivity", "====> [LOG:Native:EXCEPTION] Error in super.configureFlutterEngine(): ${e.message}", e)
        }

        Log.i("CallRem_AlarmActivity", "====> [LOG:Native] Registering MethodChannel '$SCHEDULER_CHANNEL'...")
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SCHEDULER_CHANNEL)
        channel?.setMethodCallHandler { call, result ->
            Log.i("CallRem_AlarmActivity", "====> [LOG:Native] MethodCall received from Dart: '${call.method}' with arguments: ${call.arguments}")
            when (call.method) {
                "flutterReady" -> {
                    Log.i("CallRem_AlarmActivity", "====> [LOG:Native] Handshake Received: Flutter NativeAlarmService is ready!")
                    isFlutterReady = true
                    deliverAlarmPayloadIfReady()
                    result.success(true)
                }
                "getInitialAlarmPayload" -> {
                    val payload = alarmReminderId
                    alarmReminderId = null
                    val keyguardManager = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
                    val isLocked = keyguardManager.isKeyguardLocked
                    val payloadMap = mapOf(
                        "reminderId" to payload,
                        "isLocked" to isLocked
                    )
                    Log.i("CallRem_AlarmActivity", "====> [LOG:Native] MethodChannel getInitialAlarmPayload returning map: $payloadMap")
                    result.success(payloadMap)
                }
                "stopNativeService" -> {
                    Log.i("CallRem_AlarmActivity", "====> [LOG:Native] MethodChannel stopNativeService called")
                    stopNativeForegroundService()
                    result.success(true)
                }
                "dismissAlarmActivity" -> {
                    Log.i("CallRem_AlarmActivity", "====> [LOG:Native] MethodChannel dismissAlarmActivity called")
                    dismissAndFinish()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }
}
