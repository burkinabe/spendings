package com.spendings.spendings.sms

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.File

class SmsQueueTest {
    @get:Rule
    val folder = TemporaryFolder()

    private val file: File get() = File(folder.root, SmsQueue.FILE_NAME)

    private fun queue(maxEntries: Int = SmsQueue.MAX_ENTRIES): SmsQueue {
        var next = 0
        return SmsQueue(file, maxEntries) { "id-${next++}" }
    }

    @Test
    fun emptyWithoutFile() {
        assertEquals(emptyList<QueuedSms>(), queue().pending())
        assertFalse(file.exists())
    }

    @Test
    fun addThenReadInOrder() {
        val q = queue()
        q.add("OrangeMoney", "Transfert de 5000 FCFA", 1_000L)
        q.add("Moov Money", "Paiement de 2000 FCFA", 2_000L)

        assertEquals(
            listOf(
                QueuedSms("id-0", "OrangeMoney", "Transfert de 5000 FCFA", 1_000L),
                QueuedSms("id-1", "Moov Money", "Paiement de 2000 FCFA", 2_000L),
            ),
            q.pending(),
        )
    }

    @Test
    fun survivesNewInstance() {
        queue().add("OrangeMoney", "texte", 1L)

        // Le récepteur et le canal ont chacun leur instance.
        assertEquals(1, SmsQueue(file).pending().size)
    }

    @Test
    fun keepsSpecialCharacters() {
        val body = "Ligne 1\nLigne 2 « guillemets » \"échappés\" \\ et émojis 💸"
        queue().add("Moov Money", body, 3L)

        assertEquals(body, SmsQueue(file).pending().single().body)
        assertEquals(1, file.readLines().size)
    }

    @Test
    fun acknowledgeRemovesOnlyGivenIds() {
        val q = queue()
        q.add("OrangeMoney", "a", 1L)
        q.add("OrangeMoney", "b", 2L)
        q.add("OrangeMoney", "c", 3L)

        q.acknowledge(listOf("id-0", "id-2", "inconnu"))

        assertEquals(listOf("b"), q.pending().map { it.body })
    }

    @Test
    fun acknowledgeEverythingDeletesFile() {
        val q = queue()
        q.add("OrangeMoney", "a", 1L)

        q.acknowledge(listOf("id-0"))

        assertTrue(q.pending().isEmpty())
        assertFalse(file.exists())
    }

    @Test
    fun clearEmptiesQueue() {
        val q = queue()
        q.add("OrangeMoney", "a", 1L)
        q.add("Moov Money", "b", 2L)

        q.clear()

        assertTrue(q.pending().isEmpty())
        assertFalse(file.exists())
    }

    @Test
    fun dropsOldestBeyondLimit() {
        val q = queue(maxEntries = 3)
        for (i in 1..5) q.add("OrangeMoney", "sms $i", i.toLong())

        assertEquals(listOf("sms 3", "sms 4", "sms 5"), q.pending().map { it.body })
    }

    @Test
    fun defaultLimitIs500() {
        assertEquals(500, SmsQueue.MAX_ENTRIES)
    }

    @Test
    fun skipsUnreadableLinesWithoutLosingOthers() {
        val q = queue()
        q.add("OrangeMoney", "a", 1L)
        file.appendText("ceci n'est pas du JSON\n{\"id\":\"x\"}\n\n")
        q.add("Moov Money", "b", 2L)

        assertEquals(listOf("a", "b"), q.pending().map { it.body })
    }

    @Test
    fun noTemporaryFileLeft() {
        queue().add("OrangeMoney", "a", 1L)

        assertEquals(listOf(SmsQueue.FILE_NAME), folder.root.list()!!.toList())
    }
}
