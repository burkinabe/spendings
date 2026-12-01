package com.spendings.spendings.sms

/** Une ligne de `content://sms/inbox` (colonnes `_id`, `address`, `body`, `date`). */
data class InboxRow(val id: Long, val address: String?, val body: String?, val date: Long)

/** Position de lecture : dernier SMS déjà renvoyé, dans l'ordre `(date, _id)`. */
data class InboxCursor(val date: Long, val id: Long)

/** Un ancien SMS Mobile Money renvoyé à Dart. */
data class InboxSms(val id: Long, val sender: String, val body: String, val receivedAt: Long) {
    fun toMap(): Map<String, Any> = mapOf(
        "id" to id,
        "sender" to sender,
        "body" to body,
        "receivedAt" to receivedAt,
    )
}

/**
 * Une page de lecture (D4 de l'étape 4.8).
 *
 * [next] est `null` quand la période est entièrement lue. [scanned] compte
 * toutes les lignes parcourues (progression), sans rien en garder.
 */
data class InboxPage(val messages: List<InboxSms>, val next: InboxCursor?, val scanned: Int) {
    fun toMap(): Map<String, Any?> = mapOf(
        "messages" to messages.map { it.toMap() },
        "nextDate" to next?.date,
        "nextId" to next?.id,
        "scanned" to scanned,
    )
}

/**
 * Sélection SQL de la période `[fromMs, toMs[`, après [after] dans l'ordre
 * `(date, _id)` croissant. À utiliser avec [INBOX_SORT_ORDER].
 */
fun inboxSelection(fromMs: Long, toMs: Long, after: InboxCursor?): Pair<String, Array<String>> {
    if (after == null) {
        return "date >= ? AND date < ?" to arrayOf(fromMs.toString(), toMs.toString())
    }
    return "date >= ? AND date < ? AND (date > ? OR (date = ? AND _id > ?))" to arrayOf(
        fromMs.toString(),
        toMs.toString(),
        after.date.toString(),
        after.date.toString(),
        after.id.toString(),
    )
}

const val INBOX_SORT_ORDER = "date ASC, _id ASC"

/**
 * Parcourt [rows] (déjà triées et limitées à la période) et garde au plus
 * [limit] SMS d'expéditeurs Mobile Money. Les autres lignes sont parcourues
 * sans être copiées. Quand la limite est atteinte, la page suivante reprend
 * après le dernier SMS gardé ; sinon la lecture est terminée.
 */
fun selectInboxPage(rows: Sequence<InboxRow>, limit: Int): InboxPage {
    require(limit > 0) { "limit doit être positive" }
    val kept = ArrayList<InboxSms>()
    var scanned = 0
    for (row in rows) {
        scanned++
        val sender = row.address ?: continue
        if (!MobileMoneySenders.isMobileMoneySender(sender)) continue
        kept += InboxSms(row.id, sender, row.body.orEmpty(), row.date)
        if (kept.size == limit) {
            return InboxPage(kept, InboxCursor(row.date, row.id), scanned)
        }
    }
    return InboxPage(kept, next = null, scanned = scanned)
}
