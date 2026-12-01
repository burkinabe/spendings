package com.spendings.spendings.sms

import org.json.JSONException
import org.json.JSONObject
import java.io.File
import java.util.UUID

/** Un SMS Mobile Money en attente de traitement par Dart. */
data class QueuedSms(
    val id: String,
    val sender: String,
    val body: String,
    /** Réception, en millisecondes UTC. */
    val receivedAt: Long,
) {
    fun toMap(): Map<String, Any> = mapOf(
        "id" to id,
        "sender" to sender,
        "body" to body,
        "receivedAt" to receivedAt,
    )
}

/**
 * File des SMS reçus quand Dart ne peut pas les traiter tout de suite
 * (D3 de l'étape 4.7) : un fichier JSON Lines privé, une ligne par SMS.
 *
 * Le fichier vit dans `noBackupFilesDir` (exclu de la sauvegarde Android).
 * Toutes les opérations passent par un verrou commun au processus : le
 * récepteur et le canal peuvent créer chacun leur instance. Une ligne
 * illisible est ignorée sans perdre les autres. Aucun texte n'est journalisé.
 */
class SmsQueue(
    private val file: File,
    private val maxEntries: Int = MAX_ENTRIES,
    private val newId: () -> String = { UUID.randomUUID().toString() },
) {
    /** Ajoute un SMS ; au-delà de [maxEntries], les plus anciens sont abandonnés. */
    fun add(sender: String, body: String, receivedAt: Long): QueuedSms = synchronized(LOCK) {
        val entry = QueuedSms(newId(), sender, body, receivedAt)
        write((read() + entry).takeLast(maxEntries))
        entry
    }

    /** Entrées en attente, de la plus ancienne à la plus récente. */
    fun pending(): List<QueuedSms> = synchronized(LOCK) { read() }

    /** Retire les entrées [ids] (traitées par Dart) ; les autres restent. */
    fun acknowledge(ids: Collection<String>) = synchronized(LOCK) {
        if (ids.isEmpty()) return@synchronized
        val remove = ids.toSet()
        write(read().filterNot { it.id in remove })
    }

    /** Vide la file (désactivation, D7). */
    fun clear() = synchronized(LOCK) {
        file.delete()
        Unit
    }

    private fun read(): List<QueuedSms> {
        if (!file.exists()) return emptyList()
        return file.readLines(Charsets.UTF_8).mapNotNull(::decode)
    }

    private fun write(entries: List<QueuedSms>) {
        if (entries.isEmpty()) {
            file.delete()
            return
        }
        file.parentFile?.mkdirs()
        val tmp = File(file.parentFile, "${file.name}.tmp")
        tmp.writeText(
            entries.joinToString(separator = "\n", postfix = "\n", transform = ::encode),
            Charsets.UTF_8,
        )
        // Remplacement du fichier : renommage atomique quand c'est possible.
        if (!tmp.renameTo(file)) {
            file.delete()
            if (!tmp.renameTo(file)) {
                tmp.copyTo(file, overwrite = true)
                tmp.delete()
            }
        }
    }

    private fun encode(entry: QueuedSms): String = JSONObject()
        .put("id", entry.id)
        .put("sender", entry.sender)
        .put("body", entry.body)
        .put("receivedAt", entry.receivedAt)
        .toString()

    private fun decode(line: String): QueuedSms? {
        if (line.isBlank()) return null
        return try {
            val json = JSONObject(line)
            QueuedSms(
                id = json.getString("id"),
                sender = json.getString("sender"),
                body = json.getString("body"),
                receivedAt = json.getLong("receivedAt"),
            )
        } catch (e: JSONException) {
            null
        }
    }

    companion object {
        const val FILE_NAME = "mobile_money_sms_queue.jsonl"
        const val MAX_ENTRIES = 500

        private val LOCK = Any()
    }
}
