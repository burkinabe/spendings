package com.spendings.spendings.sms

/**
 * Premier tri des SMS reçus (D2 de l'étape 4.7) : même règle que
 * `isMobileMoneySender` en Dart (espaces retirés, minuscules). Dart refiltre
 * et analyse ensuite ; tout autre SMS est ignoré sans être stocké.
 *
 * Garder [KNOWN] identique aux expéditeurs reconnus par les parseurs Dart.
 */
object MobileMoneySenders {
    private val KNOWN = setOf("orangemoney", "moovmoney")

    fun isMobileMoneySender(sender: String?): Boolean {
        if (sender == null) return false
        val normalized = sender.filterNot { it.isWhitespace() }.lowercase()
        return normalized in KNOWN
    }
}
