package com.spendings.spendings.sms

import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class InboxPageTest {
    private fun row(id: Long, address: String?, date: Long, body: String? = "sms $id") =
        InboxRow(id, address, body, date)

    @Test
    fun keepsOnlyMobileMoneySenders() {
        val rows = sequenceOf(
            row(1, "OrangeMoney", 100),
            row(2, "+22670000000", 101),
            row(3, "Moov Money", 102),
            row(4, null, 103),
            row(5, "Wave", 104),
        )

        val page = selectInboxPage(rows, limit = 200)

        assertEquals(listOf(1L, 3L), page.messages.map { it.id })
        assertEquals(listOf("OrangeMoney", "Moov Money"), page.messages.map { it.sender })
        assertEquals(5, page.scanned)
        assertNull("période entièrement lue", page.next)
    }

    @Test
    fun keepsBodyAndDate() {
        val page = selectInboxPage(sequenceOf(row(7, "OrangeMoney", 1_700_000_000_000, "Transfert")), 10)

        assertEquals(InboxSms(7, "OrangeMoney", "Transfert", 1_700_000_000_000), page.messages.single())
    }

    @Test
    fun missingBodyBecomesEmpty() {
        val page = selectInboxPage(sequenceOf(row(1, "OrangeMoney", 1, body = null)), 10)

        assertEquals("", page.messages.single().body)
    }

    @Test
    fun stopsAtLimitWithCursorOnLastKept() {
        var read = 0
        val rows = sequence {
            for (i in 1L..10L) {
                read++
                yield(row(i, if (i % 2 == 0L) "OrangeMoney" else "Maman", 1000 + i))
            }
        }

        val page = selectInboxPage(rows, limit = 2)

        assertEquals(listOf(2L, 4L), page.messages.map { it.id })
        assertEquals(InboxCursor(1004, 4), page.next)
        assertEquals(4, page.scanned)
        assertEquals("lecture arrêtée à la limite", 4, read)
    }

    @Test
    fun exactlyLimitLeftStillGivesCursor() {
        // La page suivante, vide, confirmera la fin : pas de faux « terminé ».
        val page = selectInboxPage(sequenceOf(row(1, "OrangeMoney", 1)), limit = 1)

        assertEquals(InboxCursor(1, 1), page.next)
    }

    @Test
    fun emptyPeriod() {
        val page = selectInboxPage(emptySequence(), limit = 200)

        assertEquals(emptyList<InboxSms>(), page.messages)
        assertNull(page.next)
        assertEquals(0, page.scanned)
    }

    @Test(expected = IllegalArgumentException::class)
    fun limitMustBePositive() {
        selectInboxPage(emptySequence(), limit = 0)
    }

    @Test
    fun selectionWithoutCursor() {
        val (selection, args) = inboxSelection(100, 200, after = null)

        assertEquals("date >= ? AND date < ?", selection)
        assertArrayEquals(arrayOf("100", "200"), args)
    }

    @Test
    fun selectionAfterCursorKeepsSameDateHigherIds() {
        val (selection, args) = inboxSelection(100, 200, InboxCursor(150, 42))

        assertEquals("date >= ? AND date < ? AND (date > ? OR (date = ? AND _id > ?))", selection)
        assertArrayEquals(arrayOf("100", "200", "150", "150", "42"), args)
        assertEquals("date ASC, _id ASC", INBOX_SORT_ORDER)
    }

    @Test
    fun pagesFollowEachOtherWithoutGapOrRepeat() {
        // Simule la base : même date pour plusieurs SMS, filtrage par curseur.
        val inbox = listOf(
            row(1, "OrangeMoney", 10),
            row(2, "OrangeMoney", 10),
            row(3, "Maman", 10),
            row(4, "Moov Money", 10),
            row(5, "OrangeMoney", 11),
        )
        fun query(after: InboxCursor?) = inbox
            .filter { after == null || it.date > after.date || (it.date == after.date && it.id > after.id) }
            .sortedWith(compareBy({ it.date }, { it.id }))
            .asSequence()

        val seen = mutableListOf<Long>()
        var after: InboxCursor? = null
        var pages = 0
        do {
            val page = selectInboxPage(query(after), limit = 2)
            seen += page.messages.map { it.id }
            after = page.next
            pages++
        } while (after != null && pages < 10)

        assertEquals(listOf(1L, 2L, 4L, 5L), seen)
    }

    @Test
    fun pageToMap() {
        val map = InboxPage(listOf(InboxSms(1, "OrangeMoney", "a", 5)), InboxCursor(5, 1), 3).toMap()

        assertEquals(5L, map["nextDate"])
        assertEquals(1L, map["nextId"])
        assertEquals(3, map["scanned"])
        assertEquals(
            listOf(mapOf("id" to 1L, "sender" to "OrangeMoney", "body" to "a", "receivedAt" to 5L)),
            map["messages"],
        )
    }
}
