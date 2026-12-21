package com.originalstudio.zerotapai

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import java.io.ByteArrayOutputStream
import org.junit.Assert.assertNull
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test

class BlenderVisualEvidenceComposerTest {
    @Test
    fun combinesReferenceAndCurrentScreenIntoOneReadableJpeg() {
        val reference = solidJpeg(Color.rgb(225, 30, 30))
        val screen = solidJpeg(Color.rgb(25, 50, 225))

        val combined = BlenderVisualEvidenceComposer.composeReferenceAndScreen(reference, screen)
        assertNotNull(combined)
        assertTrue((combined?.size ?: Int.MAX_VALUE) <= 6 * 1024 * 1024)

        val bytes = combined ?: return
        val decoded = BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
        assertNotNull(decoded)
        val image = decoded ?: return
        try {
            assertTrue(image.width == 1600)
            val sampleY = image.height / 2
            val left = Color.red(image.getPixel(404, sampleY))
            val leftBlue = Color.blue(image.getPixel(404, sampleY))
            val right = Color.red(image.getPixel(1196, sampleY))
            val rightBlue = Color.blue(image.getPixel(1196, sampleY))

            assertTrue("Left panel must contain the red reference.", left > leftBlue * 2)
            assertTrue("Right panel must contain the blue Blender screen.", rightBlue > right * 2)
        } finally {
            image.recycle()
        }
    }

    @Test
    fun rejectsInvalidOrOversizedImageInputs() {
        val valid = solidJpeg(Color.GREEN)
        assertNull(BlenderVisualEvidenceComposer.composeReferenceAndScreen(byteArrayOf(1, 2, 3), valid))
        assertNull(
            BlenderVisualEvidenceComposer.composeReferenceAndScreen(
                valid,
                ByteArray(6 * 1024 * 1024 + 1)
            )
        )
    }

    private fun solidJpeg(color: Int): ByteArray {
        val bitmap = Bitmap.createBitmap(128, 96, Bitmap.Config.ARGB_8888)
        return try {
            bitmap.eraseColor(color)
            ByteArrayOutputStream().use { output ->
                check(bitmap.compress(Bitmap.CompressFormat.JPEG, 94, output))
                output.toByteArray()
            }
        } finally {
            bitmap.recycle()
        }
    }
}
