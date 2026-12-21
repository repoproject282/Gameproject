package com.originalstudio.zerotapai.test

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

internal data class FakeImageReceipt(
    val action: String?,
    val mimeType: String?,
    val prompt: String?,
    val imageUri: Uri?,
    val clipDataUri: Uri?,
    val imageBytes: ByteArray?,
    val readError: String?
)

/** Test-APK-only stand-in for ChatGPT's Android image share receiver. */
internal object FakeChatGptImageReceipt {
    @Volatile
    var latest: FakeImageReceipt? = null
        private set

    @Volatile
    private var receivedLatch = CountDownLatch(1)

    fun reset() {
        latest = null
        receivedLatch = CountDownLatch(1)
    }

    fun publish(receipt: FakeImageReceipt) {
        latest = receipt
        receivedLatch.countDown()
    }

    fun await(timeout: Long, unit: TimeUnit): Boolean =
        receivedLatch.await(timeout, unit)
}

class FakeChatGptImageReceiverActivity : Activity() {
    @Suppress("DEPRECATION")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val shareIntent = intent
        val imageUri = if (Build.VERSION.SDK_INT >= 33) {
            shareIntent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            shareIntent.getParcelableExtra(Intent.EXTRA_STREAM) as? Uri
        }
        val clipUri = shareIntent.clipData
            ?.takeIf { it.itemCount > 0 }
            ?.getItemAt(0)
            ?.uri

        var imageBytes: ByteArray? = null
        var readError: String? = null
        try {
            val uri = imageUri
                ?: throw IllegalArgumentException("EXTRA_STREAM did not contain an image URI.")
            val input = contentResolver.openInputStream(uri)
                ?: throw IllegalStateException("ContentResolver returned no stream.")
            try {
                val output = java.io.ByteArrayOutputStream()
                val buffer = ByteArray(8192)
                while (true) {
                    val count = input.read(buffer)
                    if (count < 0) break
                    if (count > 0) output.write(buffer, 0, count)
                }
                imageBytes = output.toByteArray()
            } finally {
                input.close()
            }
        } catch (error: Exception) {
            readError = error.javaClass.simpleName + ": " + (error.message ?: "image read failed")
        }

        FakeChatGptImageReceipt.publish(
            FakeImageReceipt(
                action = shareIntent.action,
                mimeType = shareIntent.type,
                prompt = shareIntent.getStringExtra(Intent.EXTRA_TEXT),
                imageUri = imageUri,
                clipDataUri = clipUri,
                imageBytes = imageBytes,
                readError = readError
            )
        )
        finish()
    }
}
