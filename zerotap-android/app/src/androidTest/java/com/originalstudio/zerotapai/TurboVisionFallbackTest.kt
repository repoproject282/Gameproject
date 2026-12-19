package com.originalstudio.zerotapai

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class TurboVisionFallbackTest {
    @Test
    fun fallsBackToGemmaWhenTurboNativeRuntimeIsMissing() {
        val result = describeScreenWithFallback(
            turboDescribe = { throw UnsatisfiedLinkError("FastVLM native library unavailable") },
            gemmaDescribe = { "The Godot editor is visible." }
        )

        assertTrue(result.usedGemmaFallback)
        assertTrue(result.description.contains("Gemma fallback used"))
        assertTrue(result.description.endsWith("The Godot editor is visible."))
    }

    @Test
    fun prefersFastVlmWhenItReturnsAUsefulDescription() {
        val result = describeScreenWithFallback(
            turboDescribe = { "Godot editor with Scene dock." },
            gemmaDescribe = { throw AssertionError("Gemma should not be called") }
        )

        assertFalse(result.usedGemmaFallback)
        assertEquals("Godot editor with Scene dock.", result.description)
    }

    @Test(expected = IllegalStateException::class)
    fun rejectsEmptyDescriptionsFromBothModels() {
        describeScreenWithFallback(
            turboDescribe = { "" },
            gemmaDescribe = { "" }
        )
    }
}
