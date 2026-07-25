package com.example.callrem

import android.app.Application
import android.util.Log
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugins.GeneratedPluginRegistrant

class MainApplication : Application() {
    companion object {
        const val ALARM_ENGINE_ID = "callrem_alarm_engine"
    }

    override fun onCreate() {
        super.onCreate()
        Log.i("CallRem_MainApplication", "===> Pre-warming FlutterEngine for instant AlarmActivity launch...")
        try {
            val flutterEngine = FlutterEngine(this)

            // CRITICAL: Register all Flutter plugins on the pre-warmed engine!
            Log.i("CallRem_MainApplication", "--> Registering GeneratedPluginRegistrant on cached FlutterEngine...")
            GeneratedPluginRegistrant.registerWith(flutterEngine)
            Log.i("CallRem_MainApplication", "<-- GeneratedPluginRegistrant registered successfully!")

            Log.i("CallRem_MainApplication", "--> Executing Dart entrypoint (main.dart)...")
            flutterEngine.dartExecutor.executeDartEntrypoint(
                DartExecutor.DartEntrypoint.createDefault()
            )
            Log.i("CallRem_MainApplication", "<-- executeDartEntrypoint() executed successfully! Dart VM is running.")

            FlutterEngineCache.getInstance().put(ALARM_ENGINE_ID, flutterEngine)
            val cached = FlutterEngineCache.getInstance().get(ALARM_ENGINE_ID)
            Log.i("CallRem_MainApplication", "<--- FlutterEngine cached with ID '$ALARM_ENGINE_ID'. Cache lookup is null? ${cached == null}")
        } catch (e: Exception) {
            Log.e("CallRem_MainApplication", "!!! Error pre-warming FlutterEngine", e)
        }
    }
}
