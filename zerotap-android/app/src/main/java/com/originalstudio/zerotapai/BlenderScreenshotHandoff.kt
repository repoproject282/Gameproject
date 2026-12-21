package com.originalstudio.zerotapai

import android.content.ClipData
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Point
import android.content.Intent
import android.net.Uri
import java.io.ByteArrayOutputStream
import java.io.File

/**
 * Geometry and visual identity for one Blender screenshot actually prepared
 * for a ChatGPT image handoff. GPT coordinates are relative to the Blender
 * screen panel, not the phone's whole display.
 */
internal data class BlenderScreenshotGrounding(
    val packageName: String,
    val capturedAtMillis: Long,
    val imageWidth: Int,
    val imageHeight: Int,
    val screenWidth: Int,
    val screenHeight: Int,
    val appLeft: Int,
    val appTop: Int,
    val appRight: Int,
    val appBottom: Int,
    val windowCapture: Boolean,
    val visualHash: Long
) {
    fun isFreshForForegroundApp(
        foregroundPackageName: String?,
        nowMillis: Long,
        maxAgeMillis: Long = BlenderScreenshotHandoff.MAX_AGE_MILLIS
    ): Boolean {
        val foreground = foregroundPackageName?.trim().orEmpty()
        val age = nowMillis - capturedAtMillis
        return packageName.isNotBlank() &&
            foreground.equals(packageName, ignoreCase = true) &&
            capturedAtMillis > 0L &&
            age in 0L..maxAgeMillis &&
            imageWidth > 0 && imageHeight > 0 &&
            screenWidth > 0 && screenHeight > 0 &&
            appRight > appLeft && appBottom > appTop &&
            appLeft >= 0 && appTop >= 0 &&
            appRight <= screenWidth && appBottom <= screenHeight
    }

    fun hasSameCaptureGeometry(other: BlenderScreenshotGrounding): Boolean =
        packageName.equals(other.packageName, ignoreCase = true) &&
            imageWidth == other.imageWidth &&
            imageHeight == other.imageHeight &&
            screenWidth == other.screenWidth &&
            screenHeight == other.screenHeight &&
            appLeft == other.appLeft &&
            appTop == other.appTop &&
            appRight == other.appRight &&
            appBottom == other.appBottom &&
            windowCapture == other.windowCapture

    fun isVisuallySimilarTo(other: BlenderScreenshotGrounding, maxHashDistance: Int = 12): Boolean {
        if (!hasSameCaptureGeometry(other) || maxHashDistance !in 0..64) return false
        return java.lang.Long.bitCount(visualHash xor other.visualHash) <= maxHashDistance
    }

    /** Resolve GPT's normalized 0..1000 screenshot-panel coordinate into screen pixels. */
    fun resolveScreenPoint(normalizedX: Double, normalizedY: Double): Point? {
        if (!normalizedX.isFinite() || !normalizedY.isFinite() ||
            normalizedX !in 0.0..1000.0 || normalizedY !in 0.0..1000.0 ||
            imageWidth <= 0 || imageHeight <= 0 ||
            screenWidth <= 0 || screenHeight <= 0 ||
            appRight <= appLeft || appBottom <= appTop
        ) return null

        val screenX = if (windowCapture) {
            appLeft + normalizedX / 1000.0 * (appRight - appLeft)
        } else {
            normalizedX / 1000.0 * screenWidth
        }
        val screenY = if (windowCapture) {
            appTop + normalizedY / 1000.0 * (appBottom - appTop)
        } else {
            normalizedY / 1000.0 * screenHeight
        }
        val x = screenX.toInt().coerceIn(0, screenWidth - 1)
        val y = screenY.toInt().coerceIn(0, screenHeight - 1)
        if (x !in appLeft until appRight || y !in appTop until appBottom) return null
        return Point(x, y)
    }
}

/**
 * Forwards one fresh Blender screenshot to ChatGPT. A queued reference is
 * composited with the screenshot in-place so the existing cache cleanup still
 * deletes the single labelled JPEG after the handoff.
 */
internal object BlenderScreenshotHandoff {
    const val MAX_SCREENSHOT_BYTES = 6 * 1024 * 1024
    const val MAX_AGE_MILLIS = 45_000L

    /** Average-hash fingerprint used to refuse stale or visibly changed viewport frames. */
    fun visualHash(bitmap: Bitmap): Long {
        val small = Bitmap.createScaledBitmap(bitmap, 8, 8, true)
        try {
            val pixels = IntArray(64)
            small.getPixels(pixels, 0, 8, 0, 0, 8, 8)
            val luminance = IntArray(64) { index ->
                val color = pixels[index]
                val red = (color shr 16) and 0xff
                val green = (color shr 8) and 0xff
                val blue = color and 0xff
                (red * 299 + green * 587 + blue * 114) / 1000
            }
            val average = luminance.average()
            var hash = 0L
            for (value in luminance) {
                hash = hash shl 1
                if (value >= average) hash = hash or 1L
            }
            return hash
        } finally {
            if (small !== bitmap) small.recycle()
        }
    }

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
