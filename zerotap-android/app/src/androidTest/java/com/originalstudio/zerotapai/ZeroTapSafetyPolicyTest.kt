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
        listOf("Buy", "Purchase", "Subscribe", "Pay", "Pay now", "Order now", "Book now", "Get Premium", "Place order", "Confirm order", "Donate", "Add to cart", "Add to basket", "Start free trial", "Upgrade plan")
            .forEach { label -> assertTrue("Expected to block: $label", ZeroTapSafetyPolicy.isRestrictedAction(label)) }
    }

    @Test
    fun blocksCheckoutScreenEvenWhenTargetButtonLooksHarmless() {
        listOf(
            "Checkout\nPayment method\nContinue",
            "Card number\nExpiry date\nSecurity code",
            "Buy now\nContinue",
            "Purchase\nContinue",
            "Pay\nContinue",
            "Subscribe\nContinue",
            "Order now\nContinue",
            "Book now\nContinue",
            "Get Premium\nContinue",
            "Free trial\nContinue",
            "Upgrade plan\nContinue",
            "Donate\nContinue"
        ).forEach { screen ->
            assertTrue("Expected to block restricted screen: $screen", ZeroTapSafetyPolicy.isRestrictedScreen(screen))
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
            "Send money",
            "Transfer funds",
            "Wire transfer",
            "Withdraw",
            "Withdrawal",
            "Cash out",
            "Add funds",
            "Add money",
            "Top up",
            "Top-up wallet",
            "Reload wallet",
            "Recharge account",
            "Deposit cash"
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
            "bank_account_number",
            "account_number",
            "sort_code",
            "routing_number",
            "iban",
            "swift_code",
            "bic"
        ).forEach { field ->
            assertTrue("Expected to block banking field: $field", ZeroTapSafetyPolicy.isRestrictedField(field))
        }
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
