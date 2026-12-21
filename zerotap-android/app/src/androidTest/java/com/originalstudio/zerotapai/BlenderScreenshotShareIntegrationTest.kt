package com.originalstudio.zerotapai

import android.content.Intent
import android.graphics.Bitmap
import android.net.Uri
import androidx.core.content.FileProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.originalstudio.zerotapai.test.FakeChatGptImageReceiverActivity
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.TimeUnit
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

/**
 * End-to-end emulator test of Android's actual ACTION_SEND + FileProvider URI grant.
 * The receiver lives only in the androidTest APK and models the image-intake side
 * of the handoff without requiring a logged-in ChatGPT account or a paid API.
 */
@RunWith(AndroidJUnit4::class)
class BlenderScreenshotShareIntegrationTest {
    @Test
    fun androidDeliversBlenderJpegAndTaskPromptToReceivingApp() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val targetContext = instrumentation.targetContext
        val receiverContext = instrumentation.context
        val prompt = "Review the attached Blender screenshot. Describe the visible model, materials, lighting and any defects."
        val jpegBytes = createTestJpeg()
        val shareDirectory = File(targetContext.cacheDir, "zerotap-shares")
        assertTrue("Could not create the app-private screenshot cache directory.", shareDirectory.mkdirs() || shareDirectory.isDirectory)
        val screenshotFile = File.createTempFile("ci-blender-frame-", ".jpg", shareDirectory)
        var screenshotUri: Uri? = null

        try {
            screenshotFile.writeBytes(jpegBytes)
            screenshotUri = FileProvider.getUriForFile(
                targetContext,
                "${targetContext.packageName}.fileprovider",
                screenshotFile
            )
            FakeChatGptImageReceiverActivity.reset()

            val shareIntent = BlenderScreenshotHandoff.createShareIntent(
                chatGptPackageName = receiverContext.packageName,
                imageUri = screenshotUri,
                prompt = prompt
            )
            assertEquals(Intent.ACTION_SEND, shareIntent.action)
            assertEquals("image/jpeg", shareIntent.type)
            assertEquals(receiverContext.packageName, shareIntent.getPackage())
            assertTrue(shareIntent.flags and Intent.FLAG_GRANT_READ_URI_PERMISSION != 0)
            assertEquals(screenshotUri, shareIntent.clipData?.getItemAt(0)?.uri)

            // Launching the explicit-package share intent causes Android to issue
            // the temporary URI read grant to the receiving test APK.
            targetContext.startActivity(shareIntent)
            assertTrue(
                "The receiving app was not launched by Android's ACTION_SEND resolver.",
                FakeChatGptImageReceiverActivity.await(10, TimeUnit.SECONDS)
            )

            val receipt = FakeChatGptImageReceiverActivity.latest
            assertNotNull("The fake receiving app produced no receipt.", receipt)
            requireNotNull(receipt)
            assertEquals(Intent.ACTION_SEND, receipt.action)
            assertEquals("image/jpeg", receipt.mimeType)
            assertEquals(prompt, receipt.prompt)
            assertEquals(screenshotUri, receipt.imageUri)
            assertEquals(screenshotUri, receipt.clipDataUri)
            assertNull("The receiving app could not read the shared URI: ${receipt.readError}", receipt.readError)
            assertArrayEquals("The receiving app did not receive the exact JPEG bytes.", jpegBytes, receipt.imageBytes)
        } finally {
            screenshotUri?.let { uri ->
                targetContext.revokeUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            screenshotFile.delete()
        }
    }

    private fun createTestJpeg(): ByteArray {
        val bitmap = Bitmap.createBitmap(48, 32, Bitmap.Config.ARGB_8888)
        try {
            bitmap.eraseColor(android.graphics.Color.rgb(35, 110, 190))
            return ByteArrayOutputStream().use { output ->
                check(bitmap.compress(Bitmap.CompressFormat.JPEG, 90, output)) {
                    "Android could not encode the synthetic Blender preview."
                }
                output.toByteArray()
            }
        } finally {
            bitmap.recycle()
        }
    }
}
