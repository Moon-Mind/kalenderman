package com.example.flutter_application_1

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.example.flutter_application_1/widget_event"
    private var pendingEventData: Map<String, Any?>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        setupChannel(flutterEngine)
        checkIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        checkIntent(intent)
        flutterEngine?.let { engine ->
            MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
                .invokeMethod("onWidgetEvent", pendingEventData)
        }
    }

    private fun setupChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "getPendingWidgetEvent") {
                    result.success(pendingEventData)
                    pendingEventData = null
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun checkIntent(intent: Intent?) {
        if (intent?.hasExtra("widget_event_title") == true) {
            pendingEventData = mapOf(
                "title" to (intent.getStringExtra("widget_event_title") ?: ""),
                "position" to intent.getIntExtra("widget_event_position", -1)
            )
        }
    }
}
