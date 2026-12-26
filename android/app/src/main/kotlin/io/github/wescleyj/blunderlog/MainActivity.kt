package io.github.wescleyj.blunderlog

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var fromWidget = false

    override fun onCreate(savedInstanceState: Bundle?) {
        fromWidget = savedInstanceState == null && intent?.action == KingWidget.OPEN
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "blunderlog/rei").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "update" -> {
                        KingWidget.save(this@MainActivity, call.arguments as String)
                        result.success(null)
                    }
                    "canPin" -> result.success(canPin())
                    "pin" -> {
                        if (canPin()) {
                            AppWidgetManager.getInstance(this@MainActivity).requestPinAppWidget(
                                ComponentName(this@MainActivity, KingWidget::class.java), null, null,
                            )
                        }
                        result.success(null)
                    }
                    "takeLaunch" -> {
                        result.success(fromWidget)
                        fromWidget = false
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (intent.action == KingWidget.OPEN) channel?.invokeMethod("open", null)
    }

    private fun canPin() = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
        AppWidgetManager.getInstance(this).isRequestPinAppWidgetSupported &&
        KingWidget.ids(this).isEmpty()
}
