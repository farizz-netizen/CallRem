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

/**
 * Dedicated full-screen alarm activity.
 *
 * Engine strategy
 * ───────────────
 * Uses the engine pre-warmed by [MainApplication].  If the cache is empty
 * (first-ever cold start before warm-up completes) [getCachedEngineId] returns
 * null and FlutterActivity falls back to creating a fresh engine — the Dart
 * `main()` will then run [getInitialAlarmPayload] before `runApp()` to set the
 * session before the first frame.
 *
 * Payload delivery — TWO paths, ONE guard
 * ──────────────────────────────────────
 * Path A (warm engine): [configureFlutterEngine] is called on an already-running
 * Dart isolate.  The channel is registered and [onAlarmTriggered] is invoked
 * immediately.  [NativeAlarmService]'s handler is already set up; it processes
 * the message before the next vsync, so the first rendered frame is AlarmScreen.
 *
 * Path B (fresh engine): [configureFlutterEngine] runs BEFORE Dart's `main()`
 * starts.  The channel is registered with the payload cached natively.  When
 * Dart calls [getInitialAlarmPayload] (before `runApp()`), the payload is
 * returned and [AlarmService.currentSession] is set — first frame = AlarmScreen.
 *
 * The [payloadDelivered] guard ensures only ONE delivery occurs regardless of path.
 */
class AlarmActivity : FlutterActivity() {

    companion object {
        private const val TAG = "CallRem_AlarmActivity"
        private const val CHANNEL_NAME = "com.example.callrem/alarm_scheduler"
    }

    private var alarmReminderId: String? = null
    private var channel: MethodChannel? = null
    /** Set to true after the alarm payload has been dispatched to Flutter once. */
    private var payloadDelivered = false

    // ── Engine selection ──────────────────────────────────────────────────

    /**
     * Prefer the pre-warmed engine from [MainApplication].
     * Returning null causes FlutterActivity to create a fresh engine.
     */
    override fun getCachedEngineId(): String? {
        val cached = io.flutter.embedding.engine.FlutterEngineCache
            .getInstance()
            .contains(MainApplication.ALARM_ENGINE_ID)
        return if (cached) {
            Log.i(TAG, "getCachedEngineId() — using warm engine '${MainApplication.ALARM_ENGINE_ID}'")
            MainApplication.ALARM_ENGINE_ID
        } else {
            Log.w(TAG, "getCachedEngineId() — warm engine not ready, using fresh engine")
            null
        }
    }

    override fun getBackgroundMode(): FlutterActivityLaunchConfigs.BackgroundMode =
        FlutterActivityLaunchConfigs.BackgroundMode.opaque

    // ── Lifecycle ─────────────────────────────────────────────────────────

    override fun onCreate(savedInstanceState: Bundle?) {
        Log.i(TAG, "onCreate() extras=${intent?.extras}")
        applyWindowFlags()
        extractPayload(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onStart()  { Log.i(TAG, "onStart()");  super.onStart() }
    override fun onResume() { Log.i(TAG, "onResume()"); super.onResume() }
    override fun onPause()  { Log.i(TAG, "onPause()");  super.onPause() }
    override fun onStop()   { Log.i(TAG, "onStop()");   super.onStop() }

    override fun onDestroy() {
        Log.i(TAG, "onDestroy()")
        channel?.setMethodCallHandler(null)
        channel = null
        super.onDestroy()
    }

    override fun onNewIntent(intent: Intent) {
        Log.i(TAG, "onNewIntent() extras=${intent.extras}")
        super.onNewIntent(intent)
        setIntent(intent)
        applyWindowFlags()
        // A new alarm arrived — reset guard so new payload can be delivered.
        payloadDelivered = false
        alarmReminderId = null
        extractPayload(intent)
        deliverPayloadNow()
    }

    override fun finish() {
        Log.i(TAG, "finish()", Exception("finish() trace"))
        super.finish()
    }

    override fun finishAndRemoveTask() {
        Log.i(TAG, "finishAndRemoveTask()", Exception("finishAndRemoveTask() trace"))
        super.finishAndRemoveTask()
    }

    // ── Flutter engine setup ──────────────────────────────────────────────

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        Log.i(TAG, "configureFlutterEngine() — registering MethodChannel")
        super.configureFlutterEngine(flutterEngine)

        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
        channel?.setMethodCallHandler { call, result ->
            Log.i(TAG, "← Dart call: '${call.method}' args=${call.arguments}")
            when (call.method) {

                // Dart is ready (fresh-engine path only).  Deliver payload now.
                "flutterReady" -> {
                    Log.i(TAG, "flutterReady — delivering payload if not already done")
                    result.success(true)
                    deliverPayloadNow()
                }

                // Dart calls this before runApp() to synchronously prime AlarmSession.
                // Used by the FRESH engine path in main().
                "getInitialAlarmPayload" -> {
                    val id = alarmReminderId
                    alarmReminderId = null   // consume — further calls return null
                    payloadDelivered = true
                    val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
                    val map = mapOf("reminderId" to id, "isLocked" to km.isKeyguardLocked)
                    Log.i(TAG, "getInitialAlarmPayload → $map")
                    result.success(map)
                }

                "dismissAlarmActivity" -> {
                    Log.i(TAG, "dismissAlarmActivity — stopping service and finishing")
                    stopAlarmService()
                    result.success(true)
                    dismissSelf()
                }

                "stopNativeService" -> {
                    stopAlarmService()
                    result.success(true)
                }

                "scheduleAlarm", "cancelAlarm" -> result.notImplemented()

                else -> result.notImplemented()
            }
        }

        // Path A (warm engine): Dart is already running — push payload immediately.
        // Path B (fresh engine): Dart hasn't started yet — Dart will pull via
        //                        getInitialAlarmPayload() before runApp().
        deliverPayloadNow()
    }

    // ── Payload delivery ──────────────────────────────────────────────────

    /**
     * Pushes "onAlarmTriggered" to Dart exactly once.
     *
     * For a warm engine this fires from [configureFlutterEngine].  The Dart
     * event loop processes the MethodChannel message before the first vsync on
     * the new surface, so [AlarmService.currentSession] is set before any frame
     * is rendered — guaranteeing AlarmScreen is the first widget painted.
     */
    private fun deliverPayloadNow() {
        val id = alarmReminderId
        Log.i(TAG, "deliverPayloadNow() id=$id ch=${channel != null} delivered=$payloadDelivered")
        if (payloadDelivered || id == null || channel == null) return
        payloadDelivered = true
        val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        val map = mapOf("reminderId" to id, "isLocked" to km.isKeyguardLocked)
        Log.i(TAG, "→ invoking onAlarmTriggered $map")
        channel?.invokeMethod("onAlarmTriggered", map)
    }

    // ── Window / payload helpers ──────────────────────────────────────────

    private fun applyWindowFlags() {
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

    private fun extractPayload(intent: Intent?) {
        if (intent?.getBooleanExtra("from_alarm", false) == true) {
            alarmReminderId = intent.getStringExtra("reminder_id")
            Log.i(TAG, "extractPayload() reminderId=$alarmReminderId")
        }
    }

    private fun stopAlarmService() {
        try {
            applicationContext.startService(
                Intent(applicationContext, AlarmForegroundService::class.java).apply {
                    action = AlarmForegroundService.ACTION_STOP
                }
            )
            Log.i(TAG, "ACTION_STOP sent to AlarmForegroundService")
        } catch (e: Exception) {
            Log.e(TAG, "Error stopping AlarmForegroundService", e)
        }
    }

    private fun dismissSelf() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) finishAndRemoveTask()
            else finish()
        } catch (e: Exception) {
            Log.e(TAG, "dismissSelf() exception", e)
            finish()
        }
    }
}
