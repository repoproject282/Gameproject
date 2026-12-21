package com.originalstudio.zerotapai

/** Detect only explicit image/file-upload quota failures, not ordinary model usage limits. */
internal object ChatGptImageLimitFallback {
    private val uploadLimitMarkers = listOf(
        "you've reached your image upload limit",
        "you have reached your image upload limit",
        "you've reached your file upload limit",
        "you have reached your file upload limit",
        "you've reached your upload limit",
        "you have reached your upload limit",
        "reached your upload limit",
        "image upload limit reached",
        "file upload limit reached",
        "upload limit has been reached",
        "limit for image uploads has been reached",
        "daily upload limit reached",
        "too many image uploads",
        "too many file uploads",
        "too many uploads",
        "too many files uploaded",
        "maximum number of file uploads",
        "zero file uploads remaining",
        "0 file uploads remaining",
        "0 uploads remaining",
        "upload quota exceeded",
        "file upload quota exceeded"
    )

    fun isExplicitImageUploadLimitMessage(reply: String): Boolean {
        val normalized = reply.lowercase().replace(Regex("\\s+"), " ").trim()
        if (normalized.isBlank()) return false
        return uploadLimitMarkers.any(normalized::contains)
    }

    /**
     * Convert the original attached-image prompt into an honest text-only retry.
     * Keep local reference analysis, screen OCR and other task context intact.
     */
    fun buildTextOnlyFallbackPrompt(attachedPrompt: String): String {
        var result = attachedPrompt
            .replace(
                "You receive the text report AND an actual screenshot image attached from the current Blender app. Inspect the attached pixels directly.",
                "The screenshot upload was rejected by ChatGPT. You receive only the accompanying text report and any local visual analysis; you cannot inspect the original screenshot pixels."
            )
            .replace(
                "OCR_ONLY/TEXT_ONLY describes the accompanying text report only; the attached screenshot remains available for direct visual review of pixels, icons, colours, geometry, materials, lighting and viewport appearance.",
                "OCR_ONLY/TEXT_ONLY describes the available text evidence. No screenshot pixels were accepted by ChatGPT, so do not claim visual inspection of icons, colours, geometry, materials, lighting or viewport appearance."
            )
            .replace(
                "image is attached to ChatGPT for direct visual review",
                "ChatGPT rejected the image upload; only local text analysis is available"
            )
            .replace(
                "REFERENCE ANALYSIS: No local vision description was available. Inspect the labelled reference panel directly if it is visible in the attachment.",
                "REFERENCE ANALYSIS: No local vision description was available and ChatGPT did not accept the reference pixels. Do not claim to have seen the reference; rely on the written brief and ask for a new reference handoff after the upload limit resets if needed."
            )

        result = result.replace(
            Regex("VISUAL EVIDENCE: A fresh JPEG screenshot captured from Blender is attached to this message\\. Review the image itself before recommending the next action or judging asset quality\\. If the attachment is not visible in the conversation, explicitly say that visual review was unavailable; never pretend to have seen it\\.", RegexOption.IGNORE_CASE),
            "IMAGE UPLOAD FALLBACK: ChatGPT rejected the image upload. The original reference and current Blender pixels were not received. Use only the fresh screen report, on-device visual description and LOCAL REFERENCE ANALYSIS above. Be explicit about uncertainty, do not claim pixel-level review, and give ZeroTap one useful next step."
        )
        result = result.replace(
            Regex("ATTACHED IMAGE LAYOUT: One compressed JPEG contains two labelled panels\\. LEFT = the user's original design reference\\. RIGHT = the fresh Blender screen\\. Inspect both panels and compare the current model with the reference\\. If the attachment is not visible in ChatGPT, explicitly say visual review was unavailable; never pretend to have seen it\\.", RegexOption.IGNORE_CASE),
            "IMAGE UPLOAD FALLBACK: The combined reference-and-Blender image was not accepted. No original pixels were received. Use the preserved local reference description and screen report only."
        )
        result = result.replace(
            Regex("VISUAL EVIDENCE:[^\\r\\n]*", RegexOption.IGNORE_CASE),
            "IMAGE UPLOAD FALLBACK: ChatGPT rejected the image. Use text reports and local vision analysis only; do not claim visual inspection."
        )
        return result.trimEnd() +
            "\n\nIMPORTANT: This is a one-time text-only retry because ChatGPT explicitly reported an image/file upload limit. Do not request the user to repeat the brief. Preserve the original asset goal and continue from the available local evidence."
    }
}
