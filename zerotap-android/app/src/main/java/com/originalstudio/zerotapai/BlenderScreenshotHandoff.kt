package com.originalstudio.zerotapai

import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.net.Uri
import java.io.ByteArrayOutputStream
import java.io.File

/**
 * Forwards one fresh Blender screenshot to ChatGPT. A queued reference is
 * composited with the screenshot in-place so the existing cache cleanup still
 * deletes the single labelled JPEG after the handoff.
 */
internal object BlenderScreenshotHandoff {
    const val MAX_SCREENSHOT_BYTES = 6 * 1024 * 1024
    const val MAX_AGE_MILLIS = 45_000L

    private data class PendingReference(
        val context: Context,
        val jpeg: ByteArray,
        val description: String
    )

    @Volatile
    private var pendingReference: PendingReference? = null

    fun setNextReference(context: Context, jpeg: ByteArray, description: String = "") {
        require(jpeg.isNotEmpty() && jpeg.size <= MAX_SCREENSHOT_BYTES) {
            "The reference image must be a JPEG no larger than 6 MB."
        }
        clearNextReference()
        pendingReference = PendingReference(
            context.applicationContext,
            jpeg.copyOf(),
            description.trim().take(5000)
        )
    }

    fun clearNextReference() {
        pendingReference?.jpeg?.fill(0)
        pendingReference = null
    }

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
        val effectivePrompt = applyPendingReference(imageUri, prompt)
        return Intent(Intent.ACTION_SEND).apply {
            type = "image/jpeg"
            putExtra(Intent.EXTRA_STREAM, imageUri)
            putExtra(Intent.EXTRA_TEXT, effectivePrompt)
            clipData = ClipData.newRawUri("ZeroTap Blender visual evidence", imageUri)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_GRANT_READ_URI_PERMISSION)
            setPackage(chatGptPackageName)
        }
    }

    private fun applyPendingReference(imageUri: Uri, prompt: String): String {
        val pending = pendingReference ?: return prompt
        pendingReference = null

        val description = if (pending.description.isNotBlank()) {
            "\n\nLOCAL REFERENCE ANALYSIS (on-device vision):\n" +
                pending.description +
                "\nUse this as design guidance and distinguish visual facts from uncertain details."
        } else {
            "\n\nREFERENCE ANALYSIS: No local vision description was available. Inspect the labelled reference panel directly if it is visible in the attachment."
        }

        return try {
            val context = pending.context
            val expectedAuthority = context.packageName + ".fileprovider"
            if (imageUri.authority != expectedAuthority) {
                return prompt + description +
                    "\n\nREFERENCE ATTACHMENT LIMITATION: The image source was not the verified ZeroTap screenshot file. Do not claim the reference pixels were attached."
            }

            val fileName = imageUri.lastPathSegment?.takeIf {
                it.matches(Regex("[A-Za-z0-9._-]{1,120}"))
            } ?: return prompt + description +
                "\n\nREFERENCE ATTACHMENT LIMITATION: The screenshot file name could not be verified."

            val directory = File(context.cacheDir, "zerotap-shares").canonicalFile
            val target = File(directory, fileName).canonicalFile
            if (target.parentFile != directory || !target.isFile ||
                target.length() !in 1..MAX_SCREENSHOT_BYTES.toLong()
            ) {
                return prompt + description +
                    "\n\nREFERENCE ATTACHMENT LIMITATION: No valid fresh Blender screenshot file was available to combine. Do not claim the reference image is visible."
            }

            val screenshotBytes = readBoundedScreenshot(context, imageUri)
                ?: return prompt + description +
                    "\n\nREFERENCE ATTACHMENT LIMITATION: The Blender screenshot could not be read safely. Do not claim the reference image is visible."

            val combined = BlenderVisualEvidenceComposer.composeReferenceAndScreen(
                pending.jpeg, screenshotBytes
            )
            if (combined == null || combined.isEmpty() || combined.size > MAX_SCREENSHOT_BYTES) {
                return prompt + description +
                    "\n\nREFERENCE ATTACHMENT LIMITATION: The one-image comparison could not be prepared within the safe size limit. The attached image, if visible, is the Blender screenshot only."
            }

            // Keep the same FileProvider URI. The service's existing task cleanup
            // deletes this exact file when the GPT handoff finishes.
            target.writeBytes(combined)
            prompt + description +
                "\n\nATTACHED IMAGE LAYOUT: One compressed JPEG contains two labelled panels. LEFT = the user's original design reference. RIGHT = the fresh Blender screen. Inspect both panels and compare the current model with the reference. If the attachment is not visible in ChatGPT, explicitly say visual review was unavailable; never pretend to have seen it."
        } catch (_: Exception) {
            prompt + description +
                "\n\nREFERENCE ATTACHMENT LIMITATION: The contact sheet could not be prepared. The attached image, if visible, may contain only the Blender screen."
        } finally {
            pending.jpeg.fill(0)
        }
    }

    private fun readBoundedScreenshot(context: Context, uri: Uri): ByteArray? {
        return try {
            context.contentResolver.openInputStream(uri)?.use { input ->
                val output = ByteArrayOutputStream()
                val buffer = ByteArray(8192)
                var total = 0
                while (true) {
                    val read = input.read(buffer)
                    if (read < 0) break
                    total += read
                    if (total > MAX_SCREENSHOT_BYTES) return null
                    output.write(buffer, 0, read)
                }
                output.toByteArray().takeIf {
                    it.isNotEmpty() && it.size <= MAX_SCREENSHOT_BYTES
                }
            }
        } catch (_: Exception) {
            null
        }
    }
}
