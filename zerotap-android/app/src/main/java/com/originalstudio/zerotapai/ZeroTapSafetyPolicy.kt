package com.originalstudio.zerotapai

/**
 * Fail-closed policy for actions that could initiate spending or disclose payment data.
 * This policy is deliberately independent of task prompts and model output.
 */
internal object ZeroTapSafetyPolicy {
    private val restrictedPatterns = listOf(
        Regex("""\bbuy\b""", RegexOption.IGNORE_CASE),
        Regex("""\bsubscribe\b""", RegexOption.IGNORE_CASE),
        Regex("""\bpay\b""", RegexOption.IGNORE_CASE),
        Regex("""\bdonate\b""", RegexOption.IGNORE_CASE),
        Regex("""\bpurchase\b""", RegexOption.IGNORE_CASE),
        Regex("""(?im)^\s*checkout\s*$""", RegexOption.IGNORE_CASE),
        Regex("""\bpayment[\s_-]+(method|details|information)\b""", RegexOption.IGNORE_CASE),
        Regex("""\bbilling[\s_-]+(address|postcode|zip|details)\b""", RegexOption.IGNORE_CASE),
        Regex("""\b(subscribe\s+now|start\s+(a\s+)?subscription|confirm\s+subscription)\b""", RegexOption.IGNORE_CASE),
        Regex("""\border\s+now\b""", RegexOption.IGNORE_CASE),
        Regex("""\bbook\s+now\b|\breserve\s+now\b""", RegexOption.IGNORE_CASE),
        Regex("""\bget\s+premium\b|\bget\s+membership\b""", RegexOption.IGNORE_CASE),
        Regex("""\bpay\s+now\b""", RegexOption.IGNORE_CASE),
        Regex("""\bplace\s+order\b""", RegexOption.IGNORE_CASE),
        Regex("""\bconfirm\s+order\b""", RegexOption.IGNORE_CASE),
        Regex("""\bcomplete\s+(purchase|order)\b""", RegexOption.IGNORE_CASE),
        Regex("""\bconfirm\s+purchase\b""", RegexOption.IGNORE_CASE),
        Regex("""\badd\s+to\s+(cart|basket)\b""", RegexOption.IGNORE_CASE),
        Regex("""\bproceed\s+to\s+checkout\b""", RegexOption.IGNORE_CASE),
        Regex("""\bcontinue\s+to\s+payment\b""", RegexOption.IGNORE_CASE),
        Regex("""\bstart\s+(a\s+)?(free\s+)?trial\b""", RegexOption.IGNORE_CASE),
        Regex("""\bfree\s+trial\b""", RegexOption.IGNORE_CASE),
        Regex("""\bupgrade\s+(plan|account)\b""", RegexOption.IGNORE_CASE),
        Regex("""\bunlock\s+premium\b""", RegexOption.IGNORE_CASE),
        Regex("""\bcard[\s_-]+number\b""", RegexOption.IGNORE_CASE),
        Regex("""\bcredit[\s_-]+card[\s_-]+number\b""", RegexOption.IGNORE_CASE),
        Regex("""\bsecurity[\s_-]+code\b""", RegexOption.IGNORE_CASE),
        Regex("""\bcvv\b|\bcvc\b""", RegexOption.IGNORE_CASE),
        Regex("""\bexpiry[\s_-]+date\b""", RegexOption.IGNORE_CASE),
        Regex("""\brenew\s+now\b""", RegexOption.IGNORE_CASE),
        Regex("""\bdonate\s+now|\bmake\s+a\s+donation|\bdonation\s+amount|\bleave\s+a\s+tip|\badd\s+tip\b""", RegexOption.IGNORE_CASE),
        Regex("""\bin[- ]app\s+purchase(s)?\b""", RegexOption.IGNORE_CASE),
        Regex("""\btotal\s+due\b""", RegexOption.IGNORE_CASE),
        Regex("""\bpayment[\s_-]+method\b""", RegexOption.IGNORE_CASE),
        Regex("""\bsubmit\s+payment\b""", RegexOption.IGNORE_CASE),
        Regex("""\bconfirm\s+payment\b""", RegexOption.IGNORE_CASE),
        Regex("""\b(send|transfer|wire)\s+(money|funds|cash|payment)\b""", RegexOption.IGNORE_CASE),
        Regex("""\b(bank|wire)\s+transfer\b""", RegexOption.IGNORE_CASE),
        Regex("""\b(withdraw(al)?|cash\s+out)\b""", RegexOption.IGNORE_CASE),
        Regex("""\b(add|deposit)\s+(money|funds|cash)\b""", RegexOption.IGNORE_CASE),
        Regex("""\b(top[\s-]?up|reload\s+(wallet|balance)|recharge\s+(wallet|account|balance))\b""", RegexOption.IGNORE_CASE),
        Regex("""\b(bank[\s_-]+account(?:[\s_-]+number)?|account[\s_-]+number|sort[\s_-]+code|routing[\s_-]+number|iban|swift[\s_-]?(code)?|bic)\b""", RegexOption.IGNORE_CASE)
    )

    private val restrictedScreenPatterns = listOf(
        // Coordinate taps have no target label, so standalone purchase buttons must block the whole screen.
        Regex("""(?im)^\s*(buy|purchase|subscribe|pay|order)\s*$""", RegexOption.IGNORE_CASE),
        Regex("""\b(order\s+now|book\s+now|reserve\s+now)\b""", RegexOption.IGNORE_CASE),
        Regex("""(?im)^\s*checkout\s*$""", RegexOption.IGNORE_CASE),
        Regex("""\b(buy|purchase)\s+now\b""", RegexOption.IGNORE_CASE),
        Regex("""\b(subscribe\s+now|free\s+trial)\b""", RegexOption.IGNORE_CASE),
        Regex("""\bdonate\s+now\b""", RegexOption.IGNORE_CASE),
        Regex("""\b(bank|wire)\s+transfer\b""", RegexOption.IGNORE_CASE),
        Regex("""\b(send|transfer|wire)\s+(money|funds|cash|payment)\b""", RegexOption.IGNORE_CASE),
        Regex("""\b(withdraw(al)?|cash\s+out)\b""", RegexOption.IGNORE_CASE),
        Regex("""\b(add|deposit)\s+(money|funds|cash)\b""", RegexOption.IGNORE_CASE),
        Regex("""\b(top[\s-]?up|reload\s+(wallet|balance)|recharge\s+(wallet|account|balance))\b""", RegexOption.IGNORE_CASE),
        Regex("""\b(get\s+premium|get\s+membership)\b""", RegexOption.IGNORE_CASE),
        Regex("""\bpayment[\s_-]+(method|details|information)\b""", RegexOption.IGNORE_CASE),
        Regex("""\bbilling[\s_-]+(address|postcode|zip|details)\b""", RegexOption.IGNORE_CASE),
        Regex("""\bcard[\s_-]+number\b""", RegexOption.IGNORE_CASE),
        Regex("""\bsecurity[\s_-]+code\b""", RegexOption.IGNORE_CASE),
        Regex("""\bcvv\b|\bcvc\b""", RegexOption.IGNORE_CASE),
        Regex("""\bpay\s+now\b""", RegexOption.IGNORE_CASE),
        Regex("""\bplace\s+order\b|\bconfirm\s+order\b""", RegexOption.IGNORE_CASE),
        Regex("""\btotal\s+due\b""", RegexOption.IGNORE_CASE),
        Regex("""\badd\s+to\s+(cart|basket)\b""", RegexOption.IGNORE_CASE),
        Regex("""\bproceed\s+to\s+checkout\b""", RegexOption.IGNORE_CASE),
        Regex("""\bcontinue\s+to\s+payment\b""", RegexOption.IGNORE_CASE),
        Regex("""\bsubmit\s+payment\b|\bconfirm\s+payment\b""", RegexOption.IGNORE_CASE),
        Regex("""\bstart\s+(a\s+)?(free\s+)?trial\b""", RegexOption.IGNORE_CASE),
        Regex("""\bupgrade\s+(plan|account)\b|\bunlock\s+premium\b""", RegexOption.IGNORE_CASE),
        Regex("""\bleave\s+a\s+tip\b|\badd\s+tip\b""", RegexOption.IGNORE_CASE),
        Regex("""\bdonate\s+now\b|\bmake\s+a\s+donation\b""", RegexOption.IGNORE_CASE)
    )


    // During a ChatGPT/Gemini message handoff, marketing copy can mention
    // subscriptions or payment methods without making the composer a checkout.
    // Only hard transaction/form indicators block the narrowly scoped Send path.
    private val assistantMessageSubmissionRestrictedPatterns = listOf(
        Regex("""(?im)^\\s*checkout\\s*$""", RegexOption.IGNORE_CASE),
        Regex("""\\b(proceed\\s+to\\s+checkout|continue\\s+to\\s+payment|pay\\s+now|submit\\s+payment|confirm\\s+payment)\\b""", RegexOption.IGNORE_CASE),
        Regex("""\\b(place\\s+order|confirm\\s+order|complete\\s+(purchase|order)|confirm\\s+purchase|total\\s+due)\\b""", RegexOption.IGNORE_CASE),
        Regex("""\\b(credit[\\s_-]+)?card[\\s_-]+number\\b|\\bsecurity[\\s_-]+code\\b|\\bcvv\\b|\\bcvc\\b|\\bexpiry[\\s_-]+date\\b""", RegexOption.IGNORE_CASE),
        Regex("""\\b(bank|wire)\\s+transfer\\b|\\b(send|transfer|wire)\\s+(money|funds|cash|payment)\\b""", RegexOption.IGNORE_CASE),
        Regex("""\\b(withdraw(al)?|cash\\s+out)\\b|\\b(add|deposit)\\s+(money|funds|cash)\\b|\\b(top[\\s-]?up|reload\\s+(wallet|balance)|recharge\\s+(wallet|account|balance))\\b""", RegexOption.IGNORE_CASE)
    )
    private val assistantPaymentSectionPatterns = listOf(
        Regex("""\\bpayment[\\s_-]+(method|details|information)\\b""", RegexOption.IGNORE_CASE),
        Regex("""\\bbilling[\\s_-]+(address|postcode|zip|details)\\b""", RegexOption.IGNORE_CASE)
    )
    private val assistantPaymentCommitPatterns = listOf(
        Regex("""\\b(submit|confirm)\\s+payment\\b""", RegexOption.IGNORE_CASE),
        Regex("""\\b(place|confirm)\\s+order\\b""", RegexOption.IGNORE_CASE),
        Regex("""\\b(proceed\\s+to\\s+checkout|continue\\s+to\\s+payment)\\b""", RegexOption.IGNORE_CASE)
    )

    fun isRestrictedAction(actionLabel: String): Boolean =
        restrictedPatterns.any { it.containsMatchIn(actionLabel) }

    fun isRestrictedScreen(visibleScreenText: String): Boolean =
        restrictedScreenPatterns.any { it.containsMatchIn(visibleScreenText) }

    /**
     * Package identity never disables purchase protection. A handoff is not
     * permission to interact with checkout, payment, subscription, or banking UI.
     */

    /**
     * Narrow exception for sending a user-requested message in the active assistant
     * conversation. Generic advert CTAs do not block Send, but checkout, payment
     * submission, banking and payment-entry forms still fail closed. All other
     * screen interactions continue to use isRestrictedScreenForPackage().
     */
    fun isRestrictedScreenForAssistantMessageSubmission(
        packageName: String?,
        handoffPackageName: String?,
        handoffActive: Boolean,
        visibleScreenText: String
    ): Boolean {
        val isCurrentAssistantHandoff = handoffActive &&
            !packageName.isNullOrBlank() &&
            packageName.equals(handoffPackageName, ignoreCase = true)
        if (!isCurrentAssistantHandoff) {
            return isRestrictedScreenForPackage(
                packageName, handoffPackageName, handoffActive, visibleScreenText
            )
        }

        val hardTransactionSignal =
            assistantMessageSubmissionRestrictedPatterns.any { it.containsMatchIn(visibleScreenText) }
        val paymentSection = assistantPaymentSectionPatterns.any { it.containsMatchIn(visibleScreenText) }
        val paymentCommit = assistantPaymentCommitPatterns.any { it.containsMatchIn(visibleScreenText) }
        return hardTransactionSignal || (paymentSection && paymentCommit)
    }

    fun isRestrictedScreenForPackage(
        packageName: String?,
        handoffPackageName: String?,
        handoffActive: Boolean,
        visibleScreenText: String
    ): Boolean = isRestrictedScreen(visibleScreenText)

    fun isRestrictedField(fieldDescription: String): Boolean =
        isRestrictedAction(fieldDescription)
    fun isSafeFocusedEditableTarget(
        isEditable: Boolean,
        isEnabled: Boolean,
        isVisibleToUser: Boolean,
        isFocused: Boolean,
        hasUsableBounds: Boolean
    ): Boolean = isEditable && isEnabled && isVisibleToUser && isFocused && hasUsableBounds
}
