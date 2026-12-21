package com.originalstudio.zerotapai

import android.content.ComponentName
import android.content.Intent
import android.graphics.Bitmap
import android.net.Uri
import android.os.SystemClock
import androidx.core.content.FileProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.originalstudio.zerotapai.test.FakeChatGptImageReceiverActivity
import java.io.ByteArrayOutputStream
import java.io.DataInputStream
import java.io.File
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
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
    private data class ShareReceipt(
        val action: String,
        val mimeType: String,
        val prompt: String,
        val imageUri: String,
        val clipDataUri: String,
        val readError: String,
        val imageBytes: ByteArray?
    )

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
        val receiptFile = File(receiverContext.cacheDir, FakeChatGptImageReceiverActivity.RECEIPT_FILE_NAME)
        var screenshotUri: Uri? = null

        try {
            assertTrue("Could not clear the previous receiver receipt.", !receiptFile.exists() || receiptFile.delete())
            screenshotFile.writeBytes(jpegBytes)
            screenshotUri = FileProvider.getUriForFile(
                targetContext,
                "${targetContext.packageName}.fileprovider",
                screenshotFile
            )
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

            // Confirm the receiver is declared by the instrumentation APK, then
            // pin this ACTION_SEND to that component. This keeps Android's real
            // cross-app launch and URI-grant behavior while avoiding package
            // resolver ambiguity in the emulator's instrumentation environment.
            val receiverComponent = ComponentName(
                receiverContext.packageName,
                FakeChatGptImageReceiverActivity::class.java.name
            )
            val receiverActivity = receiverContext.packageManager.getActivityInfo(receiverComponent, 0)
            assertEquals(receiverContext.packageName, receiverActivity.packageName)
            shareIntent.component = receiverComponent

            // Android starts the receiver in the test APK process. Its receipt is
            // written to that APK's cache because static fields are process-local.
            targetContext.startActivity(shareIntent)
            assertTrue(
                "Android did not deliver ACTION_SEND to the test receiver.",
                awaitReceipt(receiptFile, timeoutMillis = 10_000L)
            )

            val receipt = readReceipt(receiptFile)
            assertEquals(Intent.ACTION_SEND, receipt.action)
            assertEquals("image/jpeg", receipt.mimeType)
            assertEquals(prompt, receipt.prompt)
            assertEquals(screenshotUri, Uri.parse(receipt.imageUri))
            assertEquals(screenshotUri, Uri.parse(receipt.clipDataUri))
            assertNull(
                "The receiving app could not read the shared URI: ${receipt.readError}",
                receipt.readError.takeIf { it.isNotBlank() }
            )
            assertArrayEquals("The receiving app did not receive the exact JPEG bytes.", jpegBytes, receipt.imageBytes)
        } finally {
            screenshotUri?.let { uri ->
                targetContext.revokeUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            screenshotFile.delete()
            receiptFile.delete()
        }
    }

    private fun awaitReceipt(file: File, timeoutMillis: Long): Boolean {
        val deadline = SystemClock.elapsedRealtime() + timeoutMillis
        while (!file.isFile && SystemClock.elapsedRealtime() < deadline) {
            SystemClock.sleep(50L)
        }
        return file.isFile && file.length() > 0L
    }

    private fun readReceipt(file: File): ShareReceipt {
        DataInputStream(file.inputStream().buffered()).use { input ->
            val action = input.readUTF()
            val mimeType = input.readUTF()
            val prompt = input.readUTF()
            val imageUri = input.readUTF()
            val clipDataUri = input.readUTF()
            val readError = input.readUTF()
            val imageLength = input.readInt()
            val imageBytes = if (imageLength >= 0) {
                ByteArray(imageLength).also(input::readFully)
            } else {
                null
            }
            return ShareReceipt(action, mimeType, prompt, imageUri, clipDataUri, readError, imageBytes)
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
