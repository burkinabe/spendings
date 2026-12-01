package com.spendings.spendings

import com.spendings.spendings.sms.MobileMoneySmsChannel
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var unregisterSms: (() -> Unit)? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        // Enregistre aussi les plugins (GeneratedPluginRegistrant).
        super.configureFlutterEngine(flutterEngine)
        unregisterSms = MobileMoneySmsChannel.register(
            applicationContext,
            flutterEngine.dartExecutor.binaryMessenger,
        )
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        unregisterSms?.invoke()
        unregisterSms = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
