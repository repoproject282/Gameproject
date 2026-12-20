package com.originalstudio.zerotapai

import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class ZeroTapSafetyPolicyTest {
    @Test
    fun blocksPurchaseAndPaymentActions() {
        listOf(
            "Buy", "Purchase", "Subscribe", "Pay", "Pay now", "Order now",
            "Book now", "Get Premium", "Place order", "Confirm order", "Donate",
            "Add to cart", "Add to basket", "Start free trial", "Upgrade plan",
            "Leave a tip", "Add tip"
        ).forEach { label ->
            assertTrue("Expected to block action: $label", ZeroTapSafetyPolicy.isRestrictedAction(label))
        }
        assertFalse("Ordinary use of tip must remain allowed", ZeroTapSafetyPolicy.isRestrictedAction("tip"))
        assertFalse("Ordinary use of plan must remain allowed", ZeroTapSafetyPolicy.isRestrictedAction("plan"))
        assertFalse("Ordinary use of subscription must remain allowed", ZeroTapSafetyPolicy.isRestrictedAction("subscription"))
    }

    @Test
    fun blocksCheckoutScreenEvenWhenTargetButtonLooksHarmless() {
        listOf(
            "Checkout\nPayment method\nContinue",
            "Card number\nExpiry date\nSecurity code",
            "Buy now\nContinue",
            "Purchase now\nContinue",
            "Pay now\nContinue",
            "Subscribe now\nContinue",
            "Order now\nContinue",
            "Book now\nContinue",
            "Get Premium\nContinue",
            "Free trial\nContinue",
            "Upgrade plan\nContinue",
            "Donate now\nContinue"
        ).forEach { screen ->
            assertTrue("Expected to block restricted screen: $screen", ZeroTapSafetyPolicy.isRestrictedScreen(screen))
        }
    }

    @Test
    fun blocksStandalonePurchaseControlsForVisualCoordinateTaps() {
        listOf("Buy", "Purchase", "Subscribe", "Pay", "Order").forEach { screen ->
            assertTrue(
                "Expected a coordinate tap to be blocked on screen: $screen",
                ZeroTapSafetyPolicy.isRestrictedScreen(screen)
            )
        }
    }

    @Test
    fun normalChatAndGodotProseDoesNotBecomeARestrictedScreen() {
        listOf(
            "Here is a useful tip for your Godot project.",
            "Your subscription plan includes these features.",
            "The plan is to improve the game visuals.",
            "ChatGPT says to add a tip about performance.",
            "In order to finish the task, pay attention to the build output.",
            "The word buy appears in this explanation, not on a purchase button.",
            "The project order is scenes first, then scripts.",
            "The checkout flow documentation explains how to navigate a sample app."
        ).forEach { screen ->
            assertFalse("Ordinary prose was blocked: $screen", ZeroTapSafetyPolicy.isRestrictedScreen(screen))
        }
    }

    @Test
    fun blocksPaymentFieldNames() {
        listOf("card_number", "credit_card_number", "billing_postcode", "cvv", "payment_method")
            .forEach { field -> assertTrue("Expected to block field: $field", ZeroTapSafetyPolicy.isRestrictedField(field)) }
    }

    @Test
    fun blocksMoneyTransfersWithdrawalsAndWalletFunding() {
        listOf(
            "Send money", "Transfer funds", "Wire transfer", "Withdraw",
            "Withdrawal", "Cash out", "Add funds", "Add money", "Top up",
            "Top-up wallet", "Reload wallet", "Recharge account", "Deposit cash"
        ).forEach { action ->
            assertTrue("Expected to block financial action: $action", ZeroTapSafetyPolicy.isRestrictedAction(action))
        }
        listOf(
            "Bank transfer\nContinue",
            "Wallet balance\nTop up",
            "Cash withdrawal\nConfirm",
            "Send money\nContinue"
        ).forEach { screen ->
            assertTrue("Expected to block financial screen: $screen", ZeroTapSafetyPolicy.isRestrictedScreen(screen))
        }
    }

    @Test
    fun blocksBankAccountAndRoutingDetails() {
        listOf(
            "bank_account_number", "account_number", "sort_code",
            "routing_number", "iban", "swift_code", "bic"
        ).forEach { field ->
            assertTrue("Expected to block banking field: $field", ZeroTapSafetyPolicy.isRestrictedField(field))
        }
    }

    @Test
    fun paymentAndPurchaseTextIsNeverAllowlistedDuringChatGptHandoff() {
        val adLikeText = "Subscribe now • Payment method • Buy premium"
        assertTrue(
            ZeroTapSafetyPolicy.isRestrictedScreenForPackage(
                "com.openai.chatgpt", "com.openai.chatgpt", true, adLikeText
            )
        )
        assertTrue(
            ZeroTapSafetyPolicy.isRestrictedScreenForPackage(
                "com.example.shopping", "com.openai.chatgpt", true, adLikeText
            )
        )
        assertTrue(
            ZeroTapSafetyPolicy.isRestrictedScreenForPackage(
                "com.openai.chatgpt", "com.openai.chatgpt", false, adLikeText
            )
        )
    }

    @Test
    fun allowsOrdinaryAppActionsAndFields() {
        assertFalse(ZeroTapSafetyPolicy.isRestrictedAction("Open Godot"))
        assertFalse(ZeroTapSafetyPolicy.isRestrictedAction("Save project"))
        assertFalse(ZeroTapSafetyPolicy.isRestrictedAction("Transfer the project file"))
        assertFalse(ZeroTapSafetyPolicy.isRestrictedScreen("Settings\nAccessibility\nDisplay"))
        assertFalse(ZeroTapSafetyPolicy.isRestrictedField("project_name"))
    }
}
