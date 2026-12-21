package com.originalstudio.zerotapai

import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Bitmap
import android.net.Uri
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.originalstudio.zerotapai.test.FakeChatGptImageReceiverActivity
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicReference
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

/** End-to-end emulator test of Android ACTION_SEND and the real FileProvider URI grant. */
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
        var screenshotUri: Uri? = null
        var receiptReceiverRegistered = false
        val receiptReference = AtomicReference<ShareReceipt?>()
        val receiptLatch = CountDownLatch(1)
        val receiptReceiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                receiptReference.set(
                    ShareReceipt(
                        action = intent.getStringExtra(FakeChatGptImageReceiverActivity.EXTRA_RECEIVED_ACTION).orEmpty(),
                        mimeType = intent.getStringExtra(FakeChatGptImageReceiverActivity.EXTRA_RECEIVED_MIME).orEmpty(),
                        prompt = intent.getStringExtra(FakeChatGptImageReceiverActivity.EXTRA_RECEIVED_PROMPT).orEmpty(),
                        imageUri = intent.getStringExtra(FakeChatGptImageReceiverActivity.EXTRA_RECEIVED_IMAGE_URI).orEmpty(),
                        clipDataUri = intent.getStringExtra(FakeChatGptImageReceiverActivity.EXTRA_RECEIVED_CLIP_URI).orEmpty(),
                        readError = intent.getStringExtra(FakeChatGptImageReceiverActivity.EXTRA_RECEIVED_READ_ERROR).orEmpty(),
                        imageBytes = intent.getByteArrayExtra(FakeChatGptImageReceiverActivity.EXTRA_RECEIVED_IMAGE_BYTES)
                    )
                )
                receiptLatch.countDown()
            }
        }

        try {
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

            val receiverComponent = ComponentName(receiverContext.packageName, FakeChatGptImageReceiverActivity::class.java.name)
            val receiverActivity = receiverContext.packageManager.getActivityInfo(receiverComponent, 0)
            assertEquals(receiverContext.packageName, receiverActivity.packageName)
            shareIntent.component = receiverComponent
            shareIntent.putExtra(
                FakeChatGptImageReceiverActivity.EXTRA_RECEIPT_TARGET_PACKAGE,
                targetContext.packageName
            )

            // Avoid the test APK's unavailable internal cache: the receiver returns
            // its actual bytes and metadata to the target app via a scoped broadcast.
            ContextCompat.registerReceiver(
                targetContext,
                receiptReceiver,
                IntentFilter(FakeChatGptImageReceiverActivity.ACTION_SHARE_RECEIPT),
                ContextCompat.RECEIVER_EXPORTED
            )
            receiptReceiverRegistered = true
            targetContext.startActivity(shareIntent)

            assertTrue(
                "The receiver app did not return its ACTION_SEND receipt.",
                receiptLatch.await(10, TimeUnit.SECONDS)
            )
            val receipt = receiptReference.get()
            assertTrue("The receiver returned no receipt.", receipt != null)
            assertEquals(Intent.ACTION_SEND, receipt!!.action)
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
            if (receiptReceiverRegistered) targetContext.unregisterReceiver(receiptReceiver)
            screenshotUri?.let { uri -> targetContext.revokeUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION) }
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
