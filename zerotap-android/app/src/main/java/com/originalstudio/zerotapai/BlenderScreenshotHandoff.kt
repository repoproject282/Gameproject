package com.originalstudio.zerotapai

import android.content.ClipData
import android.content.Intent
import android.net.Uri

/**
 * Small, deterministic boundary for forwarding one fresh Blender screenshot to ChatGPT.
 * The caller must additionally verify the installed app label is Blender and that
 * Android's foreground package is the same app used for the capture.
 */
internal object BlenderScreenshotHandoff {
    const val MAX_SCREENSHOT_BYTES = 6 * 1024 * 1024
    const val MAX_AGE_MILLIS = 45_000L

    fun isFreshForSameForegroundApp(
        capturedPackageName: String?,
        foregroundPackageName: String?,
        capturedAtMillis: Long,
        nowMillis: Long,
        imageSizeBytes: Int
    ): Boolean {
        val capturedPackage = capturedPackageName?.trim().orEmpty()
        val foregroundPackage = foregroundPackageName?.trim().orEmpty()
        val ageMillis = nowMillis - capturedAtMillis
        return capturedPackage.isNotBlank() &&
            foregroundPackage.isNotBlank() &&
            capturedPackage.equals(foregroundPackage, ignoreCase = true) &&
            capturedAtMillis > 0L &&
            ageMillis in 0L..MAX_AGE_MILLIS &&
            imageSizeBytes in 1..MAX_SCREENSHOT_BYTES
    }

    fun createShareIntent(
        chatGptPackageName: String,
        imageUri: Uri,
        prompt: String
    ): Intent {
        require(chatGptPackageName.isNotBlank()) { "ChatGPT package name is required." }
        require(prompt.isNotBlank()) { "The visual-review prompt is required." }
        return Intent(Intent.ACTION_SEND).apply {
            type = "image/jpeg"
            putExtra(Intent.EXTRA_STREAM, imageUri)
            putExtra(Intent.EXTRA_TEXT, prompt)
            clipData = ClipData.newRawUri("ZeroTap Blender screenshot", imageUri)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_GRANT_READ_URI_PERMISSION)
            setPackage(chatGptPackageName)
        }
    }
}
