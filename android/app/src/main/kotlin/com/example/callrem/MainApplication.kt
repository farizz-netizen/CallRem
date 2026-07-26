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
        Log.i("CallRem_MainApplication", "====> [LOG:Native] MainApplication.onCreate() CALLED")

        // Set global uncaught exception handler to catch crashes
        val defaultHandler = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { thread, throwable ->
            Log.e("CallRem_MainApplication", "====> [LOG:Native:CRASH] UNCAUGHT EXCEPTION on thread ${thread.name}: ${throwable.message}", throwable)
            defaultHandler?.uncaughtException(thread, throwable)
        }
    }
}
