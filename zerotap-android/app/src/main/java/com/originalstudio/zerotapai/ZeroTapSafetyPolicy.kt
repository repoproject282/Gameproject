package com.originalstudio.zerotapai

/**
 * Fail-closed policy for actions that could initiate spending or disclose payment data.
 * This policy is deliberately independent of task prompts and model output.
 */
internal object ZeroTapSafetyPolicy {
    private val restrictedPatterns = listOf(
        Regex("""\\bbuy\\b""", RegexOption.IGNORE_CASE),
        Regex("""\\bpurchase\\b""", RegexOption.IGNORE_CASE),
        Regex("""\\bcheckout\\b""", RegexOption.IGNORE_CASE),
        Regex("""\\bpayment(s)?\\b""", RegexOption.IGNORE_CASE),
        Regex("""\\bbilling\\b""", RegexOption.IGNORE_CASE),
        Regex("""\\bsubscribe(d|s|r)?\\b""", RegexOption.IGNORE_CASE),
        Regex("""\\bsubscription(s)?\\b""", RegexOption.IGNORE_CASE),
        Regex("""\\bpay\\s+now\\b""", RegexOption.IGNORE_CASE),
        Regex("""\\bplace\\s+order\\b""", RegexOption.IGNORE_CASE),
        Regex("""\\bconfirm\\s+order\\b""", RegexOption.IGNORE_CASE),
        Regex("""\\bcard\\s+number\\b""", RegexOption.IGNORE_CASE),
        Regex("""\\bsecurity\\s+code\\b""", RegexOption.IGNORE_CASE),
        Regex("""\\bcvv\\b|\\bcvc\\b""", RegexOption.IGNORE_CASE),
        Regex("""\\bexpiry\\s+date\\b""", RegexOption.IGNORE_CASE),
        Regex("""\\brenew\\s+now\\b""", RegexOption.IGNORE_CASE),
        Regex("""\\bdonate\\b|\\bdonation\\b""", RegexOption.IGNORE_CASE),
        Regex("""\\bin[- ]app\\s+purchase(s)?\\b""", RegexOption.IGNORE_CASE),
        Regex("""\\btotal\\s+due\\b""", RegexOption.IGNORE_CASE),
        Regex("""\\bpayment\\s+method\\b""", RegexOption.IGNORE_CASE)
    )

    /** Checks both the intended control and visible screen context before any tap/type action. */
    fun isRestrictedAction(actionLabel: String, visibleScreenText: String = ""): Boolean {
        val context = "$actionLabel\\n$visibleScreenText"
        return restrictedPatterns.any { it.containsMatchIn(context) }
    }

    fun isRestrictedField(fieldDescription: String): Boolean =
        isRestrictedAction(fieldDescription)
}
