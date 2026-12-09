package com.veemit.spendings

import android.app.Activity
import android.view.WindowManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Pose ou retire FLAG_SECURE sur la fenêtre de l'activité (D5 de l'étape
 * 7.5) : contenu masqué dans les applications récentes et captures
 * d'écran bloquées. Aucun contenu ne transite par ce canal.
 */
object SecureWindowChannel {
    private const val NAME = "com.veemit.spendings/secure_window"

    fun register(activity: Activity, messenger: BinaryMessenger) {
        MethodChannel(messenger, NAME).setMethodCallHandler { call, result ->
            when (call.method) {
                "setSecure" -> {
                    val secure = call.arguments as? Boolean ?: false
                    if (secure) {
                        activity.window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    } else {
                        activity.window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }
}
