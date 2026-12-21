package com.originalstudio.zerotapai

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.view.Gravity
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

/**
 * Optional reference preflight. It queues one local image plus its on-device
 * description for the next Blender-to-ChatGPT handoff, then opens the builder.
 */
class BlenderAssetStudioLauncherActivity : Activity() {
    private lateinit var referenceLabel: TextView
    private lateinit var statusLabel: TextView
    private var referenceJpeg: ByteArray? = null
    private var referenceDescription = ""
    private var processingReference = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        buildUi()
    }

    private fun buildUi() {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.TOP
            setPadding(24, 28, 24, 24)
        }
        root.addView(TextView(this).apply {
            text = "ZeroTap Blender Studio"
            textSize = 25f
        })
        root.addView(TextView(this).apply {
            text = "Add one optional design reference. ZeroTap will combine it with the fresh Blender view into one labelled image for GPT, helping reduce image-upload usage."
            textSize = 14f
            setPadding(0, 12, 0, 18)
        })
        root.addView(Button(this).apply {
            text = "Choose optional design reference"
            setOnClickListener { chooseReference() }
        })
        referenceLabel = TextView(this).apply {
            text = "Reference: none selected"
            textSize = 13f
            setPadding(0, 10, 0, 16)
        }
        root.addView(referenceLabel)
        root.addView(Button(this).apply {
            text = "Start Blender Studio"
            setOnClickListener { startStudio() }
        })
        statusLabel = TextView(this).apply {
            text = "Ready. A reference is optional."
            textSize = 14f
            setPadding(0, 16, 0, 0)
        }
        root.addView(statusLabel)
        setContentView(root)
    }

    private fun chooseReference() {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "image/*"
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
        }
        startActivityForResult(intent, REQUEST_REFERENCE)
    }

    @Deprecated("Uses the platform document picker for broad Android compatibility.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_REFERENCE || resultCode != RESULT_OK) return
        val uri = data?.data ?: return
        try {
            contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
        } catch (_: Exception) { }
        loadReference(uri)
    }

    private fun loadReference(uri: Uri) {
        processingReference = true
        referenceJpeg = null
        referenceDescription = ""
        referenceLabel.text = "Reference: preparing image..."
        statusLabel.text = "Preparing the reference for GPT and local vision."
        Thread({
            try {
                val jpeg = BlenderAssetStudioActivityV3.BlenderReferenceImageCodec.prepare {
                    contentResolver.openInputStream(uri)
                }
                val description = try {
                    describeReference(jpeg)
                } catch (_: Exception) {
                    ""
                }
                runOnUiThread {
                    referenceJpeg = jpeg
                    referenceDescription = description
                    processingReference = false
                    referenceLabel.text = "Reference ready: " + (uri.lastPathSegment?.substringAfterLast('/') ?: "selected image")
                    statusLabel.text = if (description.isNotBlank()) {
                        "Local visual analysis is ready as a fallback if GPT image uploads are blocked."
                    } else {
                        "Image is ready for direct GPT review. No local vision description is currently available."
                    }
                }
            } catch (error: Exception) {
                runOnUiThread {
                    referenceJpeg = null
                    referenceDescription = ""
                    processingReference = false
                    referenceLabel.text = "Reference: could not be prepared"
                    statusLabel.text = error.localizedMessage ?: "Choose another image or continue without a reference."
                }
            }
        }, "ZeroTap-Reference-Preflight").apply {
            isDaemon = true
            start()
        }
    }

    private fun describeReference(jpeg: ByteArray): String {
        val prompt = "Describe this visual reference for an original 3D game asset. Explain silhouette, proportions, visible forms, materials, colours, distinctive details and lighting. Separate clear observations from uncertain guesses. Create an original interpretation rather than copying protected logos or exact protected character designs."
        val description = LocalLanguageModel.active?.describeImage(jpeg, prompt)
            ?: VisionPsy2Model.active?.describeScreen(jpeg) { true }
            ?: TurboVisionModel.active?.describeScreen(jpeg)
            ?: ""
        return description.trim().take(5000)
    }

    private fun startStudio() {
        if (processingReference) {
            statusLabel.text = "Wait for reference preparation to finish."
            return
        }
        val jpeg = referenceJpeg
        if (jpeg != null) {
            BlenderScreenshotHandoff.setNextReference(applicationContext, jpeg, referenceDescription)
        } else {
            BlenderScreenshotHandoff.clearNextReference()
        }
        startActivity(Intent(this, BlenderAssetStudioActivityV3::class.java))
        finish()
    }

    override fun onDestroy() {
        referenceJpeg?.fill(0)
        referenceJpeg = null
        super.onDestroy()
    }

    companion object {
        private const val REQUEST_REFERENCE = 4110
    }
}
