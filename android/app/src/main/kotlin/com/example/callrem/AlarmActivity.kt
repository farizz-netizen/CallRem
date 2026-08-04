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
 * Always uses a FRESH FlutterEngine (getCachedEngineId returns null).
 *
 * MainApplication no longer pre-warms an engine with Dart running because
 * doing so caused a fatal race: main() ran with no alarm context, AppShell
 * built, then "onAlarmTriggered" arrived ~1s later → HomePage flash.
 *
 * Single startup path (FRESH engine only)
 * ────────────────────────────────────────
 * 1. [configureFlutterEngine] registers the MethodChannel with the reminderId
 *    stored natively in [alarmReminderId].
 * 2. Dart's main() starts, calls [getInitialAlarmPayload] BEFORE runApp().
 * 3. The channel handler returns the reminderId synchronously.
 * 4. [AlarmService.setSessionBeforeRunApp] primes the session.
 * 5. runApp() → CallRemApp first build → AlarmScreen.
 *    HomePage is never built.
 *
 * The [payloadDelivered] guard is kept to protect [onNewIntent] re-delivery.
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
     * Always returns null → FlutterActivity creates a fresh engine.
     *
     * A cached (pre-warmed) engine would have already run main() without alarm
     * context, causing AppShell/HomePage to render before the alarm payload
     * arrives. The fresh engine guarantees main() runs in alarm context so
     * getInitialAlarmPayload() primes AlarmScreen before the first frame.
     */
    override fun getCachedEngineId(): String? {
        Log.i(TAG, "getCachedEngineId() — returning null (always fresh engine)")
        return null
    }

    override fun getBackgroundMode(): FlutterActivityLaunchConfigs.BackgroundMode =
        FlutterActivityLaunchConfigs.BackgroundMode.opaque

    // ── Lifecycle ─────────────────────────────────────────────────────────

    override fun onCreate(savedInstanceState: Bundle?) {
        Log.i("CallRem_TIMING", "AlarmActivity.onCreate() START extras=${intent?.extras}")
        applyWindowFlags()
        extractPayload(intent)
        super.onCreate(savedInstanceState)
        Log.i("CallRem_TIMING", "AlarmActivity.onCreate() DONE (super returned)")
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
        // A new alarm arrived while AlarmActivity was already showing.
        // Reset guard and re-extract payload, then push it to the running Dart isolate.
        payloadDelivered = false
        alarmReminderId = null
        extractPayload(intent)
        // Push to Dart (the isolate is already running in this onNewIntent path).
        val id = alarmReminderId ?: return
        if (!payloadDelivered) {
            payloadDelivered = true
            alarmReminderId = null
            val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
            val map = mapOf("reminderId" to id, "isLocked" to km.isKeyguardLocked)
            Log.i(TAG, "onNewIntent → pushing onAlarmTriggered $map")
            channel?.invokeMethod("onAlarmTriggered", map)
        }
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
        Log.i("CallRem_TIMING", "AlarmActivity.configureFlutterEngine() START (fresh engine path) reminderId=$alarmReminderId")
        super.configureFlutterEngine(flutterEngine)
        Log.i("CallRem_TIMING", "AlarmActivity.configureFlutterEngine() super() returned — registering channel")

        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
        channel?.setMethodCallHandler { call, result ->
            Log.i(TAG, "← Dart call: '${call.method}' args=${call.arguments}")
            when (call.method) {

                // Dart calls this BEFORE runApp() to synchronously prime AlarmSession.
                // This is the PRIMARY payload delivery path for the fresh engine.
                "getInitialAlarmPayload" -> {
                    val id = alarmReminderId
                    alarmReminderId = null   // consume — further calls return null
                    payloadDelivered = true
                    val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
                    val map = mapOf("reminderId" to id, "isLocked" to km.isKeyguardLocked)
                    Log.i("CallRem_TIMING", "AlarmActivity → getInitialAlarmPayload responded: $map")
                    result.success(map)
                }

                // Legacy signal — kept for compatibility but not the primary path.
                "flutterReady" -> {
                    Log.i(TAG, "flutterReady received (payload already delivered via getInitialAlarmPayload)")
                    result.success(true)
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
        Log.i("CallRem_TIMING", "AlarmActivity.configureFlutterEngine() DONE")
        // No deliverPayloadNow() call here — Dart pulls via getInitialAlarmPayload()
        // before runApp(). This is the only path now that warm-engine is disabled.
    }

    // ── Payload delivery ──────────────────────────────────────────────────

    // deliverPayloadNow() removed — the warm-engine push path is gone.
    // Dart now pulls the payload synchronously via getInitialAlarmPayload()
    // in main() before runApp(). This is safer and avoids the HomePage flash.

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
