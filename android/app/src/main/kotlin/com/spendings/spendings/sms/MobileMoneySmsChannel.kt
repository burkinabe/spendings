package com.spendings.spendings.sms

import android.Manifest
import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import android.os.Handler
import android.os.Looper
import android.provider.Telephony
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
 *   `isReceiverEnabled()`, `pending()`, `acknowledge(ids)`, `clear()`,
 *   `readInbox(...)` (anciens SMS, étape 4.8) ;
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
            "readInbox" -> readInbox(call, result)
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

    /**
     * Une page d'anciens SMS Mobile Money de la boîte de réception (D4 de
     * l'étape 4.8). Arguments : `fromMs`, `toMs`, `afterDate`/`afterId`
     * (curseur, optionnels), `limit`.
     */
    private fun readInbox(call: MethodCall, result: MethodChannel.Result) {
        val from = call.argument<Number>("fromMs")?.toLong()
        val to = call.argument<Number>("toMs")?.toLong()
        val limit = call.argument<Number>("limit")?.toInt() ?: DEFAULT_PAGE_SIZE
        if (from == null || to == null || limit <= 0) {
            result.error("bad_args", "fromMs, toMs ou limit invalides", null)
            return
        }
        val afterDate = call.argument<Number>("afterDate")?.toLong()
        val afterId = call.argument<Number>("afterId")?.toLong()
        val after = if (afterDate != null && afterId != null) InboxCursor(afterDate, afterId) else null
        if (context.checkSelfPermission(Manifest.permission.READ_SMS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            result.error("permission_denied", "READ_SMS non accordée", null)
            return
        }
        background(result) {
            val (selection, args) = inboxSelection(from, to, after)
            val cursor = context.contentResolver.query(
                Telephony.Sms.Inbox.CONTENT_URI,
                arrayOf(
                    Telephony.Sms._ID,
                    Telephony.Sms.ADDRESS,
                    Telephony.Sms.BODY,
                    Telephony.Sms.DATE,
                ),
                selection,
                args,
                INBOX_SORT_ORDER,
            ) ?: return@background InboxPage(emptyList(), null, 0).toMap()
            cursor.use { c ->
                val id = c.getColumnIndexOrThrow(Telephony.Sms._ID)
                val address = c.getColumnIndexOrThrow(Telephony.Sms.ADDRESS)
                val body = c.getColumnIndexOrThrow(Telephony.Sms.BODY)
                val date = c.getColumnIndexOrThrow(Telephony.Sms.DATE)
                val rows = generateSequence {
                    if (!c.moveToNext()) {
                        null
                    } else {
                        InboxRow(
                            id = c.getLong(id),
                            address = c.getString(address),
                            // Texte lu seulement pour les expéditeurs reconnus.
                            body = if (MobileMoneySenders.isMobileMoneySender(c.getString(address))) {
                                c.getString(body)
                            } else {
                                null
                            },
                            date = c.getLong(date),
                        )
                    }
                }
                selectInboxPage(rows, limit).toMap()
            }
        }
    }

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
        const val DEFAULT_PAGE_SIZE = 200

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
