package com.originalstudio.zerotapai

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ChatGptImageLimitFallbackTest {
    @Test
    fun detectsExplicitImageAndFileUploadLimitsOnly() {
        val uploadLimitMessages = listOf(
            "You've reached your image upload limit. Try again later.",
            "The limit for image uploads has been reached today.",
            "Image upload limit reached.",
            "File upload limit reached.",
            "Too many files uploaded. You can upload more tomorrow.",
            "You have 0 file uploads remaining today."
        )
        uploadLimitMessages.forEach { message ->
            assertTrue(message, ChatGptImageLimitFallback.isExplicitImageUploadLimitMessage(message))
        }

        val unrelatedLimits = listOf(
            "You've reached your message usage limit.",
            "Groq API rate limit exceeded.",
            "Image upload limit is 20 MB per image.",
            "Image generation is temporarily unavailable.",
            "Please wait before sending another message."
        )
        unrelatedLimits.forEach { message ->
            assertFalse(message, ChatGptImageLimitFallback.isExplicitImageUploadLimitMessage(message))
        }
    }

    @Test
    fun textOnlyFallbackKeepsLocalReferenceAnalysisAndRemovesPixelClaims() {
        val attachedPrompt = """
            You receive the text report AND an actual screenshot image attached from the current Blender app. Inspect the attached pixels directly.
            OCR_ONLY/TEXT_ONLY describes the accompanying text report only; the attached screenshot remains available for direct visual review of pixels, icons, colours, geometry, materials, lighting and viewport appearance.
            LOCAL REFERENCE ANALYSIS (on-device vision):
            Dark graphite armour, broad shoulders, cyan chest panel and red eye glow.
            ATTACHED IMAGE LAYOUT: One compressed JPEG contains two labelled panels. LEFT = the user's original design reference. RIGHT = the fresh Blender screen. Inspect both panels and compare the current model with the reference. If the attachment is not visible in ChatGPT, explicitly say visual review was unavailable; never pretend to have seen it.
            VISUAL EVIDENCE: A fresh JPEG screenshot captured from Blender is attached to this message. Review the image itself before recommending the next action or judging asset quality. If the attachment is not visible in the conversation, explicitly say that visual review was unavailable; never pretend to have seen it.
        """.trimIndent()

        val fallback = ChatGptImageLimitFallback.buildTextOnlyFallbackPrompt(attachedPrompt)
        assertTrue(fallback.contains("Dark graphite armour"))
        assertTrue(fallback.contains("LOCAL REFERENCE ANALYSIS"))
        assertTrue(fallback.contains("one-time text-only retry"))
        assertFalse(fallback.contains("actual screenshot image attached"))
        assertFalse(fallback.contains("ATTACHED IMAGE LAYOUT"))
        assertFalse(fallback.contains("fresh JPEG screenshot captured from Blender is attached"))
        assertTrue(fallback.contains("current Blender pixels were not received"))
    }
}
