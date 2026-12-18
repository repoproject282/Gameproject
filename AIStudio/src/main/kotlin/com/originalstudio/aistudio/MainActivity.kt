package com.originalstudio.aistudio

import android.app.Activity
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.net.Uri
import android.os.Bundle
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast

class MainActivity : Activity() {
    private lateinit var imageCanvas: ImageCanvas
    private lateinit var status: TextView
    private lateinit var prompt: EditText

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        buildWorkspace()
    }

    private fun buildWorkspace() {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.rgb(17, 19, 25))
            setPadding(18, 18, 18, 18)
        }

        val title = TextView(this).apply {
            text = "AI STUDIO"
            textSize = 24f
            setTextColor(Color.WHITE)
            letterSpacing = 0.12f
        }
        root.addView(title)

        val subtitle = TextView(this).apply {
            text = "PRIVATE • ON-DEVICE IMAGE EDITING"
            textSize = 11f
            setTextColor(Color.rgb(130, 166, 220))
            setPadding(0, 4, 0, 14)
        }
        root.addView(subtitle)

        status = TextView(this).apply {
            text = "Offline workspace ready • AI model not installed yet"
            textSize = 12f
            setTextColor(Color.rgb(190, 198, 211))
            setPadding(0, 0, 0, 12)
        }
        root.addView(status)

        imageCanvas = ImageCanvas()
        root.addView(
            imageCanvas,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                0,
                1f
            )
        )

        val actions = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
            setPadding(0, 12, 0, 8)
        }
        actions.addView(actionButton("Open photo") { openPhoto() }, weightedParams())
        actions.addView(actionButton("Clear mask") {
            imageCanvas.clearMask()
            status.text = "Selection cleared"
        }, weightedParams())
        root.addView(actions)

        prompt = EditText(this).apply {
            hint = "Describe the change you want to make…"
            setHintTextColor(Color.GRAY)
            setTextColor(Color.WHITE)
            textSize = 15f
            setSingleLine(false)
            minLines = 2
            setPadding(14, 10, 14, 10)
            setBackgroundColor(Color.rgb(34, 38, 48))
        }
        root.addView(
            prompt,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            )
        )

        val generate = actionButton("Generate edit") {
            Toast.makeText(
                this,
                "The offline generative model is not integrated yet. Your photo stays on this device.",
                Toast.LENGTH_LONG
            ).show()
            status.text = "Workspace ready • Generative model integration is the next milestone"
        }
        root.addView(generate, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            54
        ).apply { topMargin = 10 })

        val help = TextView(this).apply {
            text = "Paint over the area to edit. No network permission is declared."
            textSize = 11f
            setTextColor(Color.rgb(135, 143, 158))
            setPadding(0, 10, 0, 0)
        }
        root.addView(help)

        val scroll = ScrollView(this).apply { addView(root) }
        setContentView(scroll)
    }

    private fun weightedParams() = LinearLayout.LayoutParams(
        0,
        48,
        1f
    ).apply { marginEnd = 8 }

    private fun actionButton(label: String, action: () -> Unit) =
        Button(this).apply {
            text = label
            isAllCaps = false
            setOnClickListener { action() }
        }

    private fun openPhoto() {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "image/*"
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        startActivityForResult(intent, REQUEST_IMAGE)
    }

    @Deprecated("Uses the system document picker for broad Android compatibility")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_IMAGE || resultCode != RESULT_OK) return
        val uri: Uri = data?.data ?: return
        try {
            contentResolver.openInputStream(uri)?.use { stream ->
                val bitmap = BitmapFactory.decodeStream(stream)
                if (bitmap == null) {
                    status.text = "Could not decode this image"
                    return
                }
                imageCanvas.setBitmap(bitmap)
                status.text = "Photo loaded locally • ${bitmap.width} × ${bitmap.height}"
            }
        } catch (error: Exception) {
            status.text = "Unable to open image: ${error.localizedMessage ?: "unknown error"}"
        }
    }

    private companion object {
        const val REQUEST_IMAGE = 4102
    }

    private inner class ImageCanvas : View(this@MainActivity) {
        private var bitmap: Bitmap? = null
        private val mask = Path()
        private val imagePaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        private val maskPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(105, 40, 145, 255)
            style = Paint.Style.STROKE
            strokeWidth = 42f
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        }
        private val imageRect = RectF()

        init {
            setBackgroundColor(Color.rgb(27, 30, 38))
            minimumHeight = 320
        }

        fun setBitmap(value: Bitmap) {
            bitmap = value
            mask.reset()
            invalidate()
        }

        fun clearMask() {
            mask.reset()
            invalidate()
        }

        override fun onDraw(canvas: Canvas) {
            super.onDraw(canvas)
            val image = bitmap
            if (image == null) {
                val p = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = Color.LTGRAY
                    textSize = 16f
                    textAlign = Paint.Align.CENTER
                }
                canvas.drawText("Open a photo to begin", width / 2f, height / 2f, p)
                return
            }
            val scale = minOf(
                width.toFloat() / image.width,
                height.toFloat() / image.height
            )
            val drawWidth = image.width * scale
            val drawHeight = image.height * scale
            val left = (width - drawWidth) / 2f
            val top = (height - drawHeight) / 2f
            imageRect.set(left, top, left + drawWidth, top + drawHeight)
            canvas.drawBitmap(image, null, imageRect, imagePaint)
            canvas.drawPath(mask, maskPaint)
        }

        override fun onTouchEvent(event: MotionEvent): Boolean {
            when (event.action) {
                MotionEvent.ACTION_DOWN -> {
                    mask.moveTo(event.x, event.y)
                    invalidate()
                    return true
                }
                MotionEvent.ACTION_MOVE -> {
                    mask.lineTo(event.x, event.y)
                    invalidate()
                    return true
                }
                MotionEvent.ACTION_UP -> {
                    mask.lineTo(event.x, event.y)
                    invalidate()
                    performClick()
                    return true
                }
            }
            return true
        }

        override fun performClick(): Boolean {
            super.performClick()
            return true
        }
    }
}
