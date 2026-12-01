package com.spendings.spendings.sms

import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Prévient Dart qu'un SMS a été mis en file, si l'app tourne (D4 de
 * l'étape 4.7). L'événement ne porte aucun contenu : Dart lit la file.
 */
object MobileMoneySmsEvents {
    private val main = Handler(Looper.getMainLooper())

    @Volatile
    private var sink: EventChannel.EventSink? = null

    internal fun attach(eventSink: EventChannel.EventSink?) {
        sink = eventSink
    }

    fun notifyQueued() {
        main.post { sink?.success(null) }
    }
}

/**
 * Canaux entre Dart et le code natif SMS (D4 de l'étape 4.7) :
 * - `spendings/mobile_money_sms` : `setReceiverEnabled(bool)`,
 *   `isReceiverEnabled()`, `pending()`, `acknowledge(ids)`, `clear()` ;
 * - `spendings/mobile_money_sms/events` : un événement par mise en file.
 *
 * Les accès à la file se font hors du fil principal.
 */
class MobileMoneySmsChannel private constructor(private val context: Context) :
    MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    private val io = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private val queue = MobileMoneySmsReceiver.queueFor(context)
    private val receiver = ComponentName(context, MobileMoneySmsReceiver::class.java)

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "setReceiverEnabled" -> {
                val enabled = call.argument<Boolean>("enabled")
                if (enabled == null) {
                    result.error("bad_args", "enabled manquant", null)
                    return
                }
                setReceiverEnabled(enabled)
                result.success(null)
            }
            "isReceiverEnabled" -> result.success(isReceiverEnabled())
            "pending" -> background(result) { queue.pending().map { it.toMap() } }
            "acknowledge" -> {
                val ids = call.argument<List<String>>("ids").orEmpty()
                background(result) { queue.acknowledge(ids); null }
            }
            "clear" -> background(result) { queue.clear(); null }
            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        MobileMoneySmsEvents.attach(events)
    }

    override fun onCancel(arguments: Any?) {
        MobileMoneySmsEvents.attach(null)
    }

    private fun setReceiverEnabled(enabled: Boolean) {
        context.packageManager.setComponentEnabledSetting(
            receiver,
            if (enabled) {
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED
            } else {
                PackageManager.COMPONENT_ENABLED_STATE_DISABLED
            },
            PackageManager.DONT_KILL_APP,
        )
    }

    private fun isReceiverEnabled(): Boolean =
        context.packageManager.getComponentEnabledSetting(receiver) ==
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED

    private fun background(result: MethodChannel.Result, work: () -> Any?) {
        io.execute {
            try {
                val value = work()
                main.post { result.success(value) }
            } catch (e: Exception) {
                // Pas de texte de SMS dans le message d'erreur.
                main.post { result.error("queue_error", e.javaClass.simpleName, null) }
            }
        }
    }

    private fun dispose() {
        MobileMoneySmsEvents.attach(null)
        io.shutdown()
    }

    companion object {
        const val METHODS = "spendings/mobile_money_sms"
        const val EVENTS = "spendings/mobile_money_sms/events"

        /** Branche les canaux ; renvoie de quoi les débrancher. */
        fun register(context: Context, messenger: BinaryMessenger): () -> Unit {
            val handler = MobileMoneySmsChannel(context.applicationContext)
            val methods = MethodChannel(messenger, METHODS).apply { setMethodCallHandler(handler) }
            val events = EventChannel(messenger, EVENTS).apply { setStreamHandler(handler) }
            return {
                methods.setMethodCallHandler(null)
                events.setStreamHandler(null)
                handler.dispose()
            }
        }
    }
}
