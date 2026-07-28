package com.example.callrem

import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.util.Log
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Standard app entry point — handles scheduling, cancellation, and overlay.
 *
 * IMPORTANT: MainActivity does NOT register "com.example.callrem/alarm_scheduler"
 * for alarm triggering. That channel is owned exclusively by AlarmActivity.
 * MainActivity only provides scheduleAlarm / cancelAlarm / overlay helpers.
 */
class MainActivity : FlutterActivity() {

    private val OVERLAY_CHANNEL   = "com.example.callrem/overlay"
    private val SCHEDULER_CHANNEL = "com.example.callrem/alarm_scheduler"

    private lateinit var overlayManager: OverlayManager
    private lateinit var alarmScheduler: AlarmScheduler

    // ── Lifecycle ─────────────────────────────────────────────────────────

    override fun onCreate(savedInstanceState: Bundle?) {
        Log.i(TAG, "onCreate() extras=${intent?.extras}")
        super.onCreate(savedInstanceState)
        applyWindowFlags()
    }

    override fun onStart()   { Log.i(TAG, "onStart()");   super.onStart() }
    override fun onResume()  { Log.i(TAG, "onResume()");  super.onResume() }
    override fun onPause()   { Log.i(TAG, "onPause()");   super.onPause() }
    override fun onStop()    { Log.i(TAG, "onStop()");    super.onStop() }
    override fun onDestroy() { Log.i(TAG, "onDestroy()"); super.onDestroy() }

    override fun onNewIntent(intent: Intent) {
        Log.i(TAG, "onNewIntent() extras=${intent.extras}")
        super.onNewIntent(intent)
        setIntent(intent)
    }

    // ── FlutterActivity engine setup ──────────────────────────────────────

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        overlayManager = OverlayManager(applicationContext)
        alarmScheduler = AlarmScheduler(applicationContext)

        // ── Overlay channel ─────────────────────────────────────────────
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, OVERLAY_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "checkOverlayPermission" -> result.success(overlayManager.checkPermission())
                    "requestOverlayPermission" -> {
                        overlayManager.requestPermission()
                        result.success(true)
                    }
                    "showOverlay" -> {
                        val title    = call.argument<String>("title")       ?: ""
                        val desc     = call.argument<String>("description") ?: ""
                        val category = call.argument<String>("category")    ?: ""
                        val ok = overlayManager.showOverlay(title, desc, category) { action ->
                            MethodChannel(
                                flutterEngine.dartExecutor.binaryMessenger, OVERLAY_CHANNEL
                            ).invokeMethod("onOverlayAction", action)
                        }
                        result.success(ok)
                    }
                    "hideOverlay" -> { overlayManager.hideOverlay(); result.success(true) }
                    else -> result.notImplemented()
                }
            }

        // ── Alarm scheduler channel ─────────────────────────────────────
        // Only scheduling/cancellation and service-stop live here.
        // "onAlarmTriggered", "getInitialAlarmPayload", and "dismissAlarmActivity"
        // are handled exclusively by AlarmActivity.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SCHEDULER_CHANNEL)
            .setMethodCallHandler { call, result ->
                Log.i(TAG, "MethodCall '${call.method}'")
                when (call.method) {
                    "scheduleAlarm" -> {
                        val id      = call.argument<String>("reminderId")          ?: ""
                        val title   = call.argument<String>("title")               ?: ""
                        val desc    = call.argument<String>("description")         ?: ""
                        val time    = (call.argument<Number>("triggerTimeMillis"))?.toLong() ?: 0L
                        val tone    = call.argument<String>("ringtone")            ?: ""
                        val ok = alarmScheduler.scheduleAlarm(id, title, desc, time, tone)
                        result.success(ok)
                    }
                    "cancelAlarm" -> {
                        val id = call.argument<String>("reminderId") ?: ""
                        alarmScheduler.cancelAlarm(id)
                        result.success(true)
                    }
                    "stopNativeService" -> {
                        val si = Intent(applicationContext, AlarmForegroundService::class.java).apply {
                            action = AlarmForegroundService.ACTION_STOP
                        }
                        applicationContext.startService(si)
                        result.success(true)
                    }
                    // "dismissAlarmActivity" sent while MainActivity is in foreground
                    // (no AlarmActivity alive) — just stop the service.
                    "dismissAlarmActivity" -> {
                        val si = Intent(applicationContext, AlarmForegroundService::class.java).apply {
                            action = AlarmForegroundService.ACTION_STOP
                        }
                        applicationContext.startService(si)
                        result.success(true)
                    }
                    // Not handled here — AlarmActivity owns these
                    "flutterReady", "getInitialAlarmPayload", "onAlarmTriggered" ->
                        result.notImplemented()

                    else -> result.notImplemented()
                }
            }
    }

    // ── Private helpers ───────────────────────────────────────────────────

    private fun applyWindowFlags() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                        WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                        WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
            )
        }
    }

    companion object {
        private const val TAG = "CallRem_MainActivity"
    }
}
