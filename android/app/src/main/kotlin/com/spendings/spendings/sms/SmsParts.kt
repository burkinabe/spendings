package com.spendings.spendings.sms

/** Une partie de SMS telle qu'Android la livre (sans dépendre d'`SmsMessage`). */
data class SmsPart(val sender: String?, val body: String?, val timestampMillis: Long)

/** Un SMS complet : ses parties réassemblées. */
data class AssembledSms(val sender: String, val body: String, val receivedAt: Long)

/**
 * Réassemble les parties d'un même `SMS_RECEIVED` (D1 de l'étape 4.7) : un
 * SMS long arrive en plusieurs parties, livrées dans l'ordre. Les parties
 * sont regroupées par expéditeur, dans l'ordre d'arrivée, et leurs textes
 * concaténés sans séparateur. La date est celle de la première partie.
 * Les parties sans expéditeur sont ignorées.
 */
fun assembleParts(parts: List<SmsPart>): List<AssembledSms> {
    val bySender = LinkedHashMap<String, MutableList<SmsPart>>()
    for (part in parts) {
        val sender = part.sender ?: continue
        bySender.getOrPut(sender) { mutableListOf() }.add(part)
    }
    return bySender.map { (sender, group) ->
        AssembledSms(
            sender = sender,
            body = group.joinToString(separator = "") { it.body.orEmpty() },
            receivedAt = group.first().timestampMillis,
        )
    }
}
