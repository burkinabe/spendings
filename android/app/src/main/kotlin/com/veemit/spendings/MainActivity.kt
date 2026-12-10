package com.veemit.spendings

import com.veemit.spendings.sms.MobileMoneySmsChannel
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterFragmentActivity() {
    private var unregisterSms: (() -> Unit)? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        // Enregistre aussi les plugins (GeneratedPluginRegistrant).
        super.configureFlutterEngine(flutterEngine)
        SecureWindowChannel.register(this, flutterEngine.dartExecutor.binaryMessenger)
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
