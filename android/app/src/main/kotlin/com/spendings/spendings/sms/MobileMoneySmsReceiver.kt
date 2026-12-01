package com.spendings.spendings.sms

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Telephony
import java.io.File

/**
 * Reçoit `SMS_RECEIVED` (D1 de l'étape 4.7). Déclaré désactivé dans le
 * manifeste : Dart ne l'active que lorsque la lecture des SMS est activée
 * et autorisée (D6). Aucune logique métier : réassemble, filtre l'expéditeur,
 * met en file, prévient Dart si l'app tourne. Les autres SMS sont ignorés
 * sans être stockés ni journalisés.
 */
class MobileMoneySmsReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return
        val messages = Telephony.Sms.Intents.getMessagesFromIntent(intent) ?: return
        val parts = messages.filterNotNull().map {
            SmsPart(
                sender = it.originatingAddress ?: it.displayOriginatingAddress,
                body = it.messageBody,
                timestampMillis = it.timestampMillis,
            )
        }
        val accepted = assembleParts(parts)
            .filter { MobileMoneySenders.isMobileMoneySender(it.sender) }
        if (accepted.isEmpty()) return

        val queue = queueFor(context)
        for (sms in accepted) queue.add(sms.sender, sms.body, sms.receivedAt)
        MobileMoneySmsEvents.notifyQueued()
    }

    companion object {
        fun queueFor(context: Context): SmsQueue =
            SmsQueue(File(context.noBackupFilesDir, SmsQueue.FILE_NAME))
    }
}
