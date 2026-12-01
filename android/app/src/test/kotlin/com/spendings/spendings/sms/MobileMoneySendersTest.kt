package com.spendings.spendings.sms

import org.json.JSONObject
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

class MobileMoneySendersTest {
    /** Même fichier que le test Dart de `isMobileMoneySender` (D2). */
    private val senders: JSONObject by lazy {
        // Les tests unitaires Gradle s'exécutent depuis `android/app`.
        val file = File("../../test/fixtures/sms/senders.json")
        JSONObject(file.readText(Charsets.UTF_8))
    }

    @Test
    fun acceptsKnownSenders() {
        val accepted = senders.getJSONArray("accepted")
        for (i in 0 until accepted.length()) {
            val sender = accepted.getString(i)
            assertTrue("« $sender » devrait être accepté", MobileMoneySenders.isMobileMoneySender(sender))
        }
    }

    @Test
    fun rejectsOtherSenders() {
        val rejected = senders.getJSONArray("rejected")
        for (i in 0 until rejected.length()) {
            val sender = rejected.getString(i)
            assertFalse("« $sender » devrait être refusé", MobileMoneySenders.isMobileMoneySender(sender))
        }
    }

    @Test
    fun rejectsMissingSender() {
        assertFalse(MobileMoneySenders.isMobileMoneySender(null))
    }
}
