package com.example.callrem

import android.app.Application
import android.util.Log

/**
 * Application subclass.
 *
 * NOTE: We intentionally do NOT pre-warm a FlutterEngine here.
 *
 * Previously, we pre-warmed the engine and ran Dart's main() in
 * MainApplication.onCreate(). The problem: main() ran with no alarm context,
 * so getInitialAlarmPayload() returned null → AppShell/HomePage built.
 * Then AlarmActivity attached to the cached engine and pushed "onAlarmTriggered"
 * ~1 second later → the flash.
 *
 * The correct architecture is:
 *   AlarmActivity always creates a fresh FlutterEngine.
 *   main() runs in alarm context → getInitialAlarmPayload() returns the payload
 *   synchronously before runApp() → AlarmScreen is the FIRST rendered frame.
 *
 * Cold-start time increases by 2–4 seconds on first alarm after process kill,
 * but correctness (no HomePage flash) is non-negotiable.
 */
class MainApplication : Application() {

    companion object {
        private const val TAG = "CallRem_MainApplication"

        /**
         * Cache key constant kept for reference but no longer used for warm-up.
         * AlarmActivity passes null from getCachedEngineId() to always use a fresh engine.
         */
        const val ALARM_ENGINE_ID = "callrem_alarm_engine"
    }

    override fun onCreate() {
        super.onCreate()
        Log.i(TAG, "MainApplication.onCreate()")

        // Global uncaught exception logger
        val defaultHandler = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { thread, throwable ->
            Log.e(TAG, "UNCAUGHT EXCEPTION on '${thread.name}': ${throwable.message}", throwable)
            defaultHandler?.uncaughtException(thread, throwable)
        }
    }
}
