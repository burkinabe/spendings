package com.spendings.spendings.sms

import org.junit.Assert.assertEquals
import org.junit.Test

class SmsPartsTest {
    @Test
    fun singlePart() {
        assertEquals(
            listOf(AssembledSms("OrangeMoney", "Transfert reçu", 10L)),
            assembleParts(listOf(SmsPart("OrangeMoney", "Transfert reçu", 10L))),
        )
    }

    @Test
    fun longSmsInTwoPartsIsJoinedInOrder() {
        val parts = listOf(
            SmsPart("Moov Money", "Vous avez envoye 5000 FCFA a ", 10L),
            SmsPart("Moov Money", "ISSOUFOU. Frais: 50 FCFA.", 11L),
        )

        assertEquals(
            listOf(
                AssembledSms(
                    "Moov Money",
                    "Vous avez envoye 5000 FCFA a ISSOUFOU. Frais: 50 FCFA.",
                    10L,
                ),
            ),
            assembleParts(parts),
        )
    }

    @Test
    fun differentSendersStaySeparateInArrivalOrder() {
        val parts = listOf(
            SmsPart("+22670000000", "Salut", 1L),
            SmsPart("OrangeMoney", "a", 2L),
            SmsPart("OrangeMoney", "b", 3L),
        )

        assertEquals(
            listOf(
                AssembledSms("+22670000000", "Salut", 1L),
                AssembledSms("OrangeMoney", "ab", 2L),
            ),
            assembleParts(parts),
        )
    }

    @Test
    fun missingSenderIgnoredAndMissingBodyEmpty() {
        val parts = listOf(
            SmsPart(null, "perdu", 1L),
            SmsPart("OrangeMoney", null, 2L),
        )

        assertEquals(listOf(AssembledSms("OrangeMoney", "", 2L)), assembleParts(parts))
    }

    @Test
    fun noParts() {
        assertEquals(emptyList<AssembledSms>(), assembleParts(emptyList()))
    }
}
