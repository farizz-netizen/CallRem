package com.example.callrem

import android.app.Application
import android.util.Log
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugins.GeneratedPluginRegistrant

/**
 * Application subclass that pre-warms a [FlutterEngine] on process start.
 *
 * Why: [AlarmActivity] is launched cold by [AlarmReceiver] with no user interaction.
 * Creating a FlutterEngine on demand inside AlarmActivity takes 4-8 seconds, causing
 * the black screen. By warming the engine here — which runs on ANY process start
 * (including the one triggered by AlarmReceiver) — the engine is ready by the time
 * AlarmActivity calls onCreate().
 *
 * The engine executes Dart's `main()` immediately. The Dart layer detects whether this
 * is an alarm launch by calling `getInitialAlarmPayload()` before `runApp()`, and sets
 * [AlarmService.currentSession] synchronously so the FIRST rendered frame is AlarmScreen.
 */
class MainApplication : Application() {

    companion object {
        private const val TAG = "CallRem_MainApplication"

        /** Shared cache key used by [AlarmActivity] to retrieve the warm engine. */
        const val ALARM_ENGINE_ID = "callrem_alarm_engine"
    }

    override fun onCreate() {
        super.onCreate()
        Log.i(TAG, "MainApplication.onCreate() — pre-warming FlutterEngine")

        // Global uncaught exception logger
        val defaultHandler = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { thread, throwable ->
            Log.e(TAG, "UNCAUGHT EXCEPTION on '${thread.name}': ${throwable.message}", throwable)
            defaultHandler?.uncaughtException(thread, throwable)
        }

        warmFlutterEngine()
    }

    private fun warmFlutterEngine() {
        try {
            val engine = FlutterEngine(this)
            // Register all Flutter plugins on the warm engine
            GeneratedPluginRegistrant.registerWith(engine)
            // Start executing Dart's main() immediately
            engine.dartExecutor.executeDartEntrypoint(
                DartExecutor.DartEntrypoint.createDefault()
            )
            FlutterEngineCache.getInstance().put(ALARM_ENGINE_ID, engine)
            Log.i(TAG, "FlutterEngine warm-up started and cached as '$ALARM_ENGINE_ID'")
        } catch (e: Exception) {
            Log.e(TAG, "Failed to pre-warm FlutterEngine — AlarmActivity will use a fresh engine", e)
        }
    }
}
