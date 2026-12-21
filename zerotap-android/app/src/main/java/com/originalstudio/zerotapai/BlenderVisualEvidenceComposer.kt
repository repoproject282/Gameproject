package com.originalstudio.zerotapai

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import java.io.ByteArrayOutputStream

/**
 * Combines a user reference and a fresh Blender screen into one labelled JPEG.
 * This uses one ChatGPT file attachment instead of spending two image uploads.
 */
internal object BlenderVisualEvidenceComposer {
    private const val MAX_INPUT_BYTES = 6 * 1024 * 1024
    private const val MAX_OUTPUT_BYTES = 6 * 1024 * 1024
    private const val OUTPUT_WIDTH = 1600
    private const val OUTER_MARGIN = 24
    private const val PANEL_GAP = 32
    private const val HEADER_HEIGHT = 64
    private const val CONTENT_GAP = 12
    private const val BOTTOM_MARGIN = 24
    private const val PANEL_MAX_HEIGHT = 1280

    fun composeReferenceAndScreen(referenceJpeg: ByteArray, screenJpeg: ByteArray): ByteArray? {
        if (referenceJpeg.isEmpty() || screenJpeg.isEmpty() ||
            referenceJpeg.size > MAX_INPUT_BYTES || screenJpeg.size > MAX_INPUT_BYTES
        ) return null

        var reference: Bitmap? = null
        var screen: Bitmap? = null
        var contactSheet: Bitmap? = null
        try {
            reference = decodeBounded(referenceJpeg) ?: return null
            screen = decodeBounded(screenJpeg) ?: return null

            val panelWidth = (OUTPUT_WIDTH - (OUTER_MARGIN * 2) - PANEL_GAP) / 2
            val imageWidth = panelWidth - 32
            val referenceSize = containedSize(reference, imageWidth, PANEL_MAX_HEIGHT)
            val screenSize = containedSize(screen, imageWidth, PANEL_MAX_HEIGHT)
            val contentHeight = maxOf(referenceSize.second, screenSize.second)
            val outputHeight = OUTER_MARGIN + HEADER_HEIGHT + CONTENT_GAP +
                contentHeight + BOTTOM_MARGIN

            contactSheet = Bitmap.createBitmap(
                OUTPUT_WIDTH, outputHeight, Bitmap.Config.ARGB_8888
            )
            val canvas = Canvas(contactSheet)
            canvas.drawColor(Color.rgb(20, 23, 30))

            val panelPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.rgb(37, 42, 52)
            }
            val imageBackgroundPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.rgb(13, 16, 22)
            }
            val labelPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.WHITE
                textSize = 28f
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            }

            val left = OUTER_MARGIN.toFloat()
            val right = (OUTER_MARGIN + panelWidth + PANEL_GAP).toFloat()
            val panelTop = OUTER_MARGIN.toFloat()
            val panelBottom = (outputHeight - BOTTOM_MARGIN).toFloat()
            for (x in listOf(left, right)) {
                canvas.drawRoundRect(
                    RectF(x, panelTop, x + panelWidth, panelBottom),
                    18f, 18f, panelPaint
                )
            }

            canvas.drawText("DESIGN REFERENCE", left + 24f, panelTop + 43f, labelPaint)
            canvas.drawText("CURRENT BLENDER SCREEN", right + 24f, panelTop + 43f, labelPaint)

            val contentTop = (OUTER_MARGIN + HEADER_HEIGHT + CONTENT_GAP).toFloat()
            drawContained(
                canvas, reference, left, contentTop, panelWidth, contentHeight,
                referenceSize, imageBackgroundPaint
            )
            drawContained(
                canvas, screen, right, contentTop, panelWidth, contentHeight,
                screenSize, imageBackgroundPaint
            )

            for (quality in intArrayOf(88, 82, 76, 70, 64, 58, 52)) {
                val bytes = ByteArrayOutputStream().use { output ->
                    if (!contactSheet.compress(Bitmap.CompressFormat.JPEG, quality, output)) {
                        throw IllegalStateException("Could not encode the combined visual evidence.")
                    }
                    output.toByteArray()
                }
                if (bytes.isNotEmpty() && bytes.size <= MAX_OUTPUT_BYTES) return bytes
            }
            return null
        } catch (_: Exception) {
            return null
        } finally {
            reference?.recycle()
            screen?.recycle()
            contactSheet?.recycle()
        }
    }

    private fun decodeBounded(bytes: ByteArray): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        if (bounds.outWidth < 1 || bounds.outHeight < 1) return null

        val largest = maxOf(bounds.outWidth, bounds.outHeight)
        var sampleSize = 1
        while (largest / sampleSize > 1600 && sampleSize < 64) sampleSize *= 2
        if (largest / sampleSize > 1600) return null

        val options = BitmapFactory.Options().apply { inSampleSize = sampleSize }
        return BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)
    }

    private fun containedSize(bitmap: Bitmap, maxWidth: Int, maxHeight: Int): Pair<Int, Int> {
        val scale = minOf(
            1f,
            maxWidth.toFloat() / bitmap.width.toFloat(),
            maxHeight.toFloat() / bitmap.height.toFloat()
        )
        return Pair(
            (bitmap.width * scale).toInt().coerceAtLeast(1),
            (bitmap.height * scale).toInt().coerceAtLeast(1)
        )
    }

    private fun drawContained(
        canvas: Canvas,
        bitmap: Bitmap,
        panelLeft: Float,
        contentTop: Float,
        panelWidth: Int,
        contentHeight: Int,
        size: Pair<Int, Int>,
        backgroundPaint: Paint
    ) {
        val imageLeft = panelLeft + (panelWidth - size.first) / 2f
        val imageTop = contentTop + (contentHeight - size.second) / 2f
        val destination = RectF(
            imageLeft, imageTop, imageLeft + size.first, imageTop + size.second
        )
        canvas.drawRect(
            panelLeft + 12f,
            contentTop - 8f,
            panelLeft + panelWidth - 12f,
            contentTop + contentHeight + 8f,
            backgroundPaint
        )
        canvas.drawBitmap(bitmap, null, destination, Paint(Paint.FILTER_BITMAP_FLAG))
    }
}
