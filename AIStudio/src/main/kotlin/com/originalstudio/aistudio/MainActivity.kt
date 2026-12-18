package com.originalstudio.aistudio

import android.app.Activity
import android.app.AlertDialog
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffColorFilter
import android.graphics.PorterDuffXfermode
import android.graphics.RectF
import android.net.Uri
import android.os.Bundle
import android.view.Gravity
import android.view.MotionEvent
import android.view.ScaleGestureDetector
import android.view.View
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ImageView
import android.widget.ScrollView
import android.widget.SeekBar
import android.widget.TextView
import android.widget.Toast
import java.util.ArrayDeque
import java.io.File
import org.json.JSONObject

class MainActivity : Activity() {
    private lateinit var imageCanvas: ImageCanvas
    private lateinit var status: TextView
    private lateinit var prompt: EditText
    private lateinit var editorView: View
    private var currentPhotoUri: Uri? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        buildWorkspace()
        restoreLastPhoto()
    }

    private fun buildWorkspace() {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.rgb(17, 19, 25))
            setPadding(18, 18, 18, 18)
        }
        root.addView(TextView(this).apply {
            text = "AI STUDIO"
            textSize = 24f
            setTextColor(Color.WHITE)
            letterSpacing = 0.12f
        })
        root.addView(TextView(this).apply {
            text = "PRIVATE • ON-DEVICE IMAGE EDITING"
            textSize = 11f
            setTextColor(Color.rgb(130, 166, 220))
            setPadding(0, 4, 0, 14)
        })
        status = TextView(this).apply {
            text = "Offline workspace ready • AI model not installed yet"
            textSize = 12f
            setTextColor(Color.rgb(190, 198, 211))
            setPadding(0, 0, 0, 12)
        }
        root.addView(status)

        imageCanvas = ImageCanvas()
        root.addView(imageCanvas, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            (440 * resources.displayMetrics.density).toInt()
        ))

        val photoActions = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
            setPadding(0, 12, 0, 6)
        }
        photoActions.addView(actionButton("Open photo") { openPhoto() }, weightedParams())
        photoActions.addView(actionButton("Save project") { saveProjectDialog() }, weightedParams())
        photoActions.addView(actionButton("Saved") { showSavedProjects() }, weightedParams())
        photoActions.addView(actionButton("Export mask") { exportMask() }, weightedParams())
        root.addView(photoActions)

        val toolActions = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
        }
        toolActions.addView(actionButton("Brush") {
            imageCanvas.setEraser(false)
            status.text = "Brush selected • paint the area to edit"
        }, weightedParams())
        toolActions.addView(actionButton("Eraser") {
            imageCanvas.setEraser(true)
            status.text = "Eraser selected • remove parts of the selection"
        }, weightedParams())
        toolActions.addView(actionButton("Undo") {
            if (imageCanvas.undo()) status.text = "Last selection stroke undone"
            else status.text = "Nothing to undo"
        }, weightedParams())
        toolActions.addView(actionButton("Redo") {
            if (imageCanvas.redo()) status.text = "Selection stroke restored"
            else status.text = "Nothing to redo"
        }, weightedParams())
        root.addView(toolActions)

        root.addView(actionButton("Clear selection") {
            if (imageCanvas.clearSelection()) status.text = "Selection cleared"
            else status.text = "There is no selection to clear"
        }, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            46
        ).apply { topMargin = 6 })

        root.addView(TextView(this).apply {
            text = "Brush size"
            textSize = 12f
            setTextColor(Color.LTGRAY)
            setPadding(0, 10, 0, 0)
        })
        val brushSize = SeekBar(this).apply {
            max = 199
            progress = 39
            setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(seekBar: SeekBar?, value: Int, fromUser: Boolean) {
                    imageCanvas.setBrushSize((value + 1).toFloat())
                }
                override fun onStartTrackingTouch(seekBar: SeekBar?) = Unit
                override fun onStopTrackingTouch(seekBar: SeekBar?) = Unit
            })
        }
        root.addView(brushSize)

        val zoomLabel = TextView(this).apply {
            text = "Canvas zoom • 1.0×"
            textSize = 12f
            setTextColor(Color.LTGRAY)
            setPadding(0, 8, 0, 0)
        }
        root.addView(zoomLabel)
        val zoom = SeekBar(this).apply {
            max = 300
            progress = 0
            setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(seekBar: SeekBar?, value: Int, fromUser: Boolean) {
                    val factor = 1f + value / 100f
                    imageCanvas.setZoom(factor)
                    zoomLabel.text = "Canvas zoom • " + String.format(java.util.Locale.US, "%.1f", factor) + "×"
                }
                override fun onStartTrackingTouch(seekBar: SeekBar?) = Unit
                override fun onStopTrackingTouch(seekBar: SeekBar?) = Unit
            })
        }
        root.addView(zoom)
        root.addView(actionButton("Fit image") {
            zoom.progress = 0
            imageCanvas.setZoom(1f)
            status.text = "Image fitted to canvas"
        }, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            44
        ))

        prompt = EditText(this).apply {
            hint = "Prompt-based replacement is next • current LaMa tool uses your brush selection"
            setHintTextColor(Color.GRAY)
            setTextColor(Color.WHITE)
            textSize = 15f
            minLines = 2
            setPadding(14, 10, 14, 10)
            setBackgroundColor(Color.rgb(34, 38, 48))
        }
        root.addView(prompt, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        ))

        root.addView(actionButton("Check offline AI / NPU") {
            checkOfflineAiRuntime()
        }, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            48
        ).apply { topMargin = 8 })

        root.addView(actionButton("Install LaMa inpainting model (.onnx)") {
            openInpaintingModel()
        }, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            48
        ))

        root.addView(actionButton("Remove object / fill selection") {
            runLocalInpainting()
        }, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            54
        ).apply { topMargin = 10 })

        root.addView(TextView(this).apply {
            text = "Selection masks are created locally. No network permission is declared."
            textSize = 11f
            setTextColor(Color.rgb(135, 143, 158))
            setPadding(0, 10, 0, 0)
        })
        editorView = ScrollView(this).apply { addView(root) }
        setContentView(editorView)
    }

    private fun checkOfflineAiRuntime() {
        status.text = "Checking offline AI runtime and Qualcomm NPU…"
        Thread {
            val result = OfflineAiRuntime(this).inspect()
            runOnUiThread {
                status.text = result.message
                Toast.makeText(this, result.message, Toast.LENGTH_LONG).show()
            }
        }.start()
    }

    private fun runLocalInpainting() {
        if (!imageCanvas.hasImage()) {
            status.text = "Open a photo before running inpainting"
            return
        }
        val modelFile = File(filesDir, "models/lama_dilated.onnx")
        if (!modelFile.isFile) {
            status.text = "Install the LaMa ONNX model before using offline object removal"
            return
        }
        val source = imageCanvas.photoCopy()
        val selection = imageCanvas.maskCopy()
        if (selection == null) {
            source.recycle()
            status.text = "Paint the area you want removed first"
            return
        }
        status.text = "Running offline LaMa • QNN NPU requested; unsupported operators may use CPU"
        Thread {
            var result: Bitmap? = null
            var failure: String? = null
            try {
                result = OfflineAiRuntime(this).runLaMaInpainting(modelFile, source, selection)
            } catch (error: Exception) {
                failure = error.localizedMessage ?: error.javaClass.simpleName
            } catch (error: LinkageError) {
                failure = "Native AI runtime could not load: ${error.message ?: error.javaClass.simpleName}"
            } finally {
                source.recycle()
                selection.recycle()
            }
            runOnUiThread {
                if (result != null) {
                    imageCanvas.setBitmap(result!!)
                    status.text = "LaMa edit completed locally • QNN requested; operator placement not yet measured"
                } else {
                    status.text = "Offline inpainting failed: ${failure ?: "unknown error"}"
                }
            }
        }.start()
    }

    private fun openInpaintingModel() {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("application/octet-stream", "application/x-onnx"))
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        startActivityForResult(intent, REQUEST_MODEL)
    }

    private fun importInpaintingModel(uri: Uri) {
        status.text = "Importing LaMa model into private app storage…"
        Thread {
            try {
                val modelDir = File(filesDir, "models")
                if (!modelDir.exists() && !modelDir.mkdirs()) throw IllegalStateException("Could not create model storage")
                val destination = File(modelDir, "lama_dilated.onnx")
                val staging = File(modelDir, "lama_dilated.onnx.part")
                staging.delete()
                var total = 0L
                contentResolver.openInputStream(uri)?.use { input ->
                    staging.outputStream().buffered().use { output ->
                        val buffer = ByteArray(128 * 1024)
                        while (true) {
                            val count = input.read(buffer)
                            if (count < 0) break
                            total += count
                            if (total > MAX_MODEL_BYTES) throw IllegalStateException("Model file exceeds the 1 GB safety limit")
                            output.write(buffer, 0, count)
                        }
                    }
                } ?: throw IllegalStateException("Could not read selected model file")
                if (total < MIN_MODEL_BYTES) throw IllegalArgumentException("Selected file is too small to be the LaMa ONNX model")
                if (destination.exists() && !destination.delete()) throw IllegalStateException("Could not replace previous model")
                if (!staging.renameTo(destination)) throw IllegalStateException("Could not finish installing model")
                val report = OfflineAiRuntime(this).inspectModel(destination)
                runOnUiThread { status.text = report }
            } catch (error: Exception) {
                runOnUiThread { status.text = "Model installation failed: ${error.localizedMessage ?: "unknown error"}" }
            }
        }.start()
    }

    private fun weightedParams() = LinearLayout.LayoutParams(0, 48, 1f)
        .apply { marginEnd = 6 }

    private fun actionButton(label: String, action: () -> Unit) =
        Button(this).apply {
            text = label
            isAllCaps = false
            setOnClickListener { action() }
        }

    private fun decodeWorkingImage(uri: Uri): Pair<Bitmap, Boolean> {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        contentResolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, bounds) }
            ?: throw IllegalStateException("Could not read selected image")
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) {
            throw IllegalArgumentException("Unsupported or invalid image")
        }
        var sample = 1
        while (bounds.outWidth.toLong() / sample * (bounds.outHeight.toLong() / sample) > MAX_WORKING_PIXELS ||
            bounds.outWidth / sample > MAX_WORKING_DIMENSION || bounds.outHeight / sample > MAX_WORKING_DIMENSION) {
            sample *= 2
        }
        val options = BitmapFactory.Options().apply { inSampleSize = sample }
        val decoded = contentResolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, options) }
            ?: throw IllegalStateException("Image decoding failed")
        return Pair(decoded, sample > 1)
    }

    private fun restoreLastPhoto() {
        val saved = getSharedPreferences(SESSION_PREFS, MODE_PRIVATE)
            .getString(KEY_LAST_PHOTO_URI, null) ?: return
        try {
            val uri = Uri.parse(saved)
            val (bitmap, downsampled) = decodeWorkingImage(uri)
            currentPhotoUri = uri
            imageCanvas.setBitmap(bitmap)
            status.text = if (downsampled) {
                "Previous photo restored • working copy reduced for memory safety"
            } else {
                "Previous photo restored from local document access"
            }
        } catch (_: Exception) {
            getSharedPreferences(SESSION_PREFS, MODE_PRIVATE).edit()
                .remove(KEY_LAST_PHOTO_URI).apply()
            status.text = "Previous photo is no longer available • open it again"
        }
    }

    private fun saveProjectDialog() {
        val uri = currentPhotoUri
        if (!imageCanvas.hasImage()) { status.text = "Open a photo before saving a project"; return }
        val nameInput = EditText(this).apply { hint = "Project name"; setText("Untitled edit"); setSelection(text.length) }
        AlertDialog.Builder(this).setTitle("Save to Saved")
            .setMessage("Save this photo reference, selection mask and prompt locally on this device?")
            .setView(nameInput).setNegativeButton("Cancel", null)
            .setPositiveButton("Save") { _, _ ->
                val name = nameInput.text.toString().trim().ifBlank { "Untitled edit" }
                try {
                    val id = "edit_" + System.currentTimeMillis()
                    val folder = File(filesDir, "saved_edits/$id")
                    if (!folder.mkdirs() && !folder.isDirectory) throw IllegalStateException("Could not create project folder")
                    val mask = imageCanvas.maskCopy() ?: throw IllegalStateException("No image mask is available")
                    try {
                        File(folder, "mask.png").outputStream().use { output ->
                            if (!mask.compress(Bitmap.CompressFormat.PNG, 100, output)) throw IllegalStateException("Could not encode selection mask")
                        }
                    } finally { mask.recycle() }
                    val savedPhoto = imageCanvas.photoCopy()
                    try {
                        File(folder, "photo.jpg").outputStream().use { output ->
                            if (!savedPhoto.compress(Bitmap.CompressFormat.JPEG, 94, output)) throw IllegalStateException("Could not save project photo")
                        }
                    } finally { savedPhoto.recycle() }
                    val thumbnail = imageCanvas.thumbnailCopy()
                    try {
                        File(folder, "thumbnail.jpg").outputStream().use { output ->
                            if (!thumbnail.compress(Bitmap.CompressFormat.JPEG, 82, output)) throw IllegalStateException("Could not create project thumbnail")
                        }
                    } finally { thumbnail.recycle() }
                    val meta = JSONObject().put("id", id).put("name", name)
                        .put("photoUri", uri?.toString() ?: "").put("savedPhoto", "photo.jpg").put("prompt", prompt.text.toString())
                        .put("maskWidth", imageCanvas.imageWidth()).put("maskHeight", imageCanvas.imageHeight())
                        .put("zoom", imageCanvas.zoom()).put("createdAt", System.currentTimeMillis())
                    File(folder, "project.json").writeText(meta.toString())
                    status.text = "Saved '$name' on this device"
                    Toast.makeText(this, "Project saved locally", Toast.LENGTH_SHORT).show()
                } catch (error: Exception) {
                    status.text = "Save failed: ${error.localizedMessage ?: "unknown error"}"
                }
            }.show()
    }

    private fun showSavedProjects() {
        val page = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; setPadding(20, 20, 20, 20); setBackgroundColor(Color.rgb(17, 19, 25)) }
        page.addView(TextView(this).apply { text = "SAVED PROJECTS"; textSize = 22f; setTextColor(Color.WHITE); setPadding(0, 0, 0, 12) })
        page.addView(actionButton("Back to editor") { setContentView(editorView) }, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 48))
        val list = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        val savedRoot = File(filesDir, "saved_edits")
        val projects = savedRoot.listFiles()?.filter { it.isDirectory && File(it, "project.json").isFile && File(it, "mask.png").isFile }?.sortedByDescending { it.lastModified() }.orEmpty()
        if (projects.isEmpty()) {
            list.addView(TextView(this).apply { text = "Nothing saved yet. Open a photo, edit its selection, then choose Save project."; textSize = 14f; setTextColor(Color.LTGRAY); setPadding(0, 24, 0, 0) })
        } else projects.forEach { folder ->
            try {
                val meta = JSONObject(File(folder, "project.json").readText())
                val name = meta.optString("name", "Untitled edit")
                val row = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL; setPadding(0, 14, 0, 14); gravity = Gravity.CENTER_VERTICAL }
                val thumbFile = File(folder, "thumbnail.jpg")
                val preview = ImageView(this).apply {
                    if (thumbFile.isFile) setImageBitmap(BitmapFactory.decodeFile(thumbFile.absolutePath))
                    else setImageResource(android.R.drawable.ic_menu_gallery)
                    scaleType = ImageView.ScaleType.CENTER_CROP
                    layoutParams = LinearLayout.LayoutParams((104 * resources.displayMetrics.density).toInt(), (88 * resources.displayMetrics.density).toInt())
                }
                row.addView(preview)
                val details = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; setPadding(12, 0, 0, 0); layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f) }
                details.addView(TextView(this).apply { text = name; textSize = 16f; setTextColor(Color.WHITE) })
                details.addView(TextView(this).apply { text = "Saved locally"; textSize = 11f; setTextColor(Color.GRAY) })
                val actions = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
                actions.addView(actionButton("Open") { openSavedProject(folder) }, weightedParams())
                actions.addView(actionButton("Rename") { renameSavedProject(folder, name) }, weightedParams())
                actions.addView(actionButton("Delete") {
                    AlertDialog.Builder(this@MainActivity).setTitle("Delete $name?")
                        .setMessage("This permanently deletes this saved project from this device.")
                        .setNegativeButton("Cancel", null).setPositiveButton("Delete") { _, _ ->
                            folder.deleteRecursively(); showSavedProjects()
                        }.show()
                }, weightedParams())
                details.addView(actions); row.addView(details); list.addView(row)
            } catch (_: Exception) { }
        }
        page.addView(ScrollView(this).apply { addView(list) }, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f))
        setContentView(page)
    }

    private fun renameSavedProject(folder: File, currentName: String) {
        val field = EditText(this).apply { setText(currentName); setSelection(text.length); hint = "Project name" }
        AlertDialog.Builder(this).setTitle("Rename project").setView(field)
            .setNegativeButton("Cancel", null)
            .setPositiveButton("Save") { _, _ ->
                val nextName = field.text.toString().trim()
                if (nextName.isBlank()) {
                    Toast.makeText(this, "A project name is required", Toast.LENGTH_SHORT).show()
                } else try {
                    val file = File(folder, "project.json")
                    val meta = JSONObject(file.readText()).put("name", nextName)
                    val temp = File(folder, "project.json.tmp")
                    temp.writeText(meta.toString())
                    if (!temp.renameTo(file)) throw IllegalStateException("Could not update project name")
                    showSavedProjects()
                } catch (error: Exception) {
                    Toast.makeText(this, "Rename failed: ${error.localizedMessage ?: "unknown error"}", Toast.LENGTH_LONG).show()
                }
            }.show()
    }

    private fun openSavedProject(folder: File) {
        try {
            val meta = JSONObject(File(folder, "project.json").readText())
            val savedPhotoFile = File(folder, meta.optString("savedPhoto", "photo.jpg"))
            val uriText = meta.optString("photoUri", "")
            val uri = if (uriText.isNotBlank()) Uri.parse(uriText) else null
            val photo = if (savedPhotoFile.isFile) {
                BitmapFactory.decodeFile(savedPhotoFile.absolutePath)
                    ?: throw IllegalStateException("Saved project photo could not be decoded")
            } else {
                val sourceUri = uri ?: throw IllegalStateException("This older project has no local photo copy or valid photo reference")
                decodeWorkingImage(sourceUri).first
            }
            val savedMask = BitmapFactory.decodeFile(File(folder, "mask.png").absolutePath)
                ?: throw IllegalStateException("Saved selection mask could not be read")
            if (savedMask.width != photo.width || savedMask.height != photo.height) {
                photo.recycle(); savedMask.recycle()
                throw IllegalStateException("Saved mask no longer matches the photo's working dimensions")
            }
            imageCanvas.setBitmap(photo)
            if (!imageCanvas.setMask(savedMask)) { savedMask.recycle(); throw IllegalStateException("Could not restore saved selection") }
            savedMask.recycle()
            currentPhotoUri = uri
            prompt.setText(meta.optString("prompt", ""))
            imageCanvas.setZoom(meta.optDouble("zoom", 1.0).toFloat())
            setContentView(editorView)
            status.text = "Opened saved project: ${meta.optString("name", "Untitled edit")}"
        } catch (error: Exception) {
            status.text = "Could not open saved project: ${error.localizedMessage ?: "unknown error"}"
            setContentView(editorView)
        }
    }

    private fun rememberPhoto(uri: Uri) {
        try {
            contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
        } catch (_: SecurityException) {
            // Some document providers do not offer persistable grants.
        }
        getSharedPreferences(SESSION_PREFS, MODE_PRIVATE).edit()
            .putString(KEY_LAST_PHOTO_URI, uri.toString()).apply()
    }

    private fun openPhoto() {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "image/*"
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
        }
        startActivityForResult(intent, REQUEST_IMAGE)
    }

    private fun exportMask() {
        if (!imageCanvas.hasImage()) {
            status.text = "Open a photo before exporting a selection"
            return
        }
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "image/png"
            putExtra(Intent.EXTRA_TITLE, "AIStudio-selection-mask.png")
        }
        startActivityForResult(intent, REQUEST_EXPORT_MASK)
    }

    @Deprecated("Uses the system document picker for broad Android compatibility")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (resultCode != RESULT_OK) return
        val uri: Uri = data?.data ?: return
        when (requestCode) {
            REQUEST_IMAGE -> {
                try {
                    val (bitmap, downsampled) = decodeWorkingImage(uri)
                    rememberPhoto(uri)
                    currentPhotoUri = uri
                    imageCanvas.setBitmap(bitmap)
                    status.text = if (downsampled) {
                        "Working copy loaded • ${bitmap.width} × ${bitmap.height} • reduced for memory safety"
                    } else {
                        "Photo loaded locally • ${bitmap.width} × ${bitmap.height}"
                    }
                } catch (error: Exception) {
                    status.text = "Unable to open image: ${error.localizedMessage ?: "unknown error"}"
                }
            }
            REQUEST_MODEL -> importInpaintingModel(uri)
            REQUEST_EXPORT_MASK -> {
                try {
                    val mask = imageCanvas.maskCopy()
                    if (mask == null) {
                        status.text = "No selection mask is available"
                        return
                    }
                    try {
                        contentResolver.openOutputStream(uri)?.use { output ->
                            if (!mask.compress(Bitmap.CompressFormat.PNG, 100, output)) {
                                throw IllegalStateException("PNG encoder failed")
                            }
                        } ?: throw IllegalStateException("Could not open destination")
                    } finally {
                        mask.recycle()
                    }
                    status.text = "Transparent PNG selection mask exported"
                } catch (error: Exception) {
                    status.text = "Mask export failed: ${error.localizedMessage ?: "unknown error"}"
                }
            }
        }
    }

    private companion object {
        const val REQUEST_IMAGE = 4102
        const val REQUEST_EXPORT_MASK = 4103
        const val REQUEST_MODEL = 4104
        const val MAX_MODEL_BYTES = 1_073_741_824L
        const val MIN_MODEL_BYTES = 1_000_000L
        const val MAX_WORKING_PIXELS = 4_000_000L
        const val MAX_WORKING_DIMENSION = 4096
        const val SESSION_PREFS = "aistudio_local_session"
        const val KEY_LAST_PHOTO_URI = "last_photo_uri"
    }

    private inner class ImageCanvas : View(this@MainActivity) {
        private var bitmap: Bitmap? = null
        private var maskBitmap: Bitmap? = null
        private var maskCanvas: Canvas? = null
        private val undoStack = ArrayDeque<Bitmap>()
        private val redoStack = ArrayDeque<Bitmap>()
        private var eraserEnabled = false
        private var brushSize = 40f
        private var zoomFactor = 1f
        private var panX = 0f
        private var panY = 0f
        private var lastGestureX = 0f
        private var lastGestureY = 0f
        private var multiTouchActive = false
        private var strokeActive = false
        private val scaleDetector = ScaleGestureDetector(context,
            object : ScaleGestureDetector.SimpleOnScaleGestureListener() {
                override fun onScale(detector: ScaleGestureDetector): Boolean {
                    zoomFactor = (zoomFactor * detector.scaleFactor).coerceIn(1f, 4f)
                    invalidate()
                    return true
                }
            })
        private var lastStrokeX = 0f
        private var lastStrokeY = 0f
        private val imageRect = RectF()
        private val imagePaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        private val maskDisplayPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
            colorFilter = PorterDuffColorFilter(Color.rgb(40, 145, 255), PorterDuff.Mode.SRC_IN)
            alpha = 175
        }
        private val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.WHITE
            style = Paint.Style.STROKE
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        }

        init {
            setBackgroundColor(Color.rgb(27, 30, 38))
            isFocusable = true
        }

        fun hasImage() = bitmap != null
        fun photoCopy(): Bitmap = bitmap?.copy(Bitmap.Config.ARGB_8888, false)
            ?: throw IllegalStateException("No photo is open")

        fun thumbnailCopy(): Bitmap {
            val source = bitmap ?: throw IllegalStateException("No photo is open")
            val scale = minOf(1f, 480f / maxOf(source.width, source.height))
            return Bitmap.createScaledBitmap(source, (source.width * scale).toInt().coerceAtLeast(1), (source.height * scale).toInt().coerceAtLeast(1), true)
        }
        fun imageWidth() = bitmap?.width ?: 0
        fun imageHeight() = bitmap?.height ?: 0
        fun zoom() = zoomFactor
        fun setMask(value: Bitmap): Boolean {
            val current = bitmap ?: return false
            if (value.width != current.width || value.height != current.height) return false
            maskBitmap?.recycle()
            maskBitmap = value.copy(Bitmap.Config.ARGB_8888, true)
            maskCanvas = Canvas(maskBitmap!!)
            clearHistory()
            invalidate()
            return true
        }

        fun setBitmap(value: Bitmap) {
            if (bitmap !== value) bitmap?.recycle()
            bitmap = value
            maskBitmap?.recycle()
            maskBitmap = Bitmap.createBitmap(value.width, value.height, Bitmap.Config.ARGB_8888)
            maskCanvas = Canvas(maskBitmap!!)
            clearHistory()
            invalidate()
        }

        fun setBrushSize(value: Float) {
            brushSize = value.coerceIn(1f, 200f)
        }

        fun setZoom(value: Float) {
            zoomFactor = value.coerceIn(1f, 4f)
            if (zoomFactor == 1f) { panX = 0f; panY = 0f }
            invalidate()
        }

        fun setEraser(enabled: Boolean) {
            eraserEnabled = enabled
        }

        fun undo(): Boolean {
            if (undoStack.isEmpty()) return false
            val current = maskBitmap ?: return false
            pushSnapshot(redoStack, current)
            maskBitmap = undoStack.removeLast()
            current.recycle()
            maskCanvas = Canvas(maskBitmap!!)
            invalidate()
            return true
        }

        fun redo(): Boolean {
            if (redoStack.isEmpty()) return false
            val current = maskBitmap ?: return false
            pushSnapshot(undoStack, current)
            maskBitmap = redoStack.removeLast()
            current.recycle()
            maskCanvas = Canvas(maskBitmap!!)
            invalidate()
            return true
        }

        fun clearSelection(): Boolean {
            val current = maskBitmap ?: return false
            if (current.isRecycled) return false
            val row = IntArray(current.width)
            var hasPaintedPixel = false
            for (y in 0 until current.height) {
                current.getPixels(row, 0, current.width, 0, y, current.width, 1)
                if (row.any { Color.alpha(it) != 0 }) {
                    hasPaintedPixel = true
                    break
                }
            }
            if (!hasPaintedPixel) return false
            saveUndoSnapshot()
            maskCanvas?.drawColor(Color.TRANSPARENT, PorterDuff.Mode.CLEAR)
            redoStack.forEach { it.recycle() }
            redoStack.clear()
            invalidate()
            return true
        }

        fun maskCopy(): Bitmap? = maskBitmap?.copy(Bitmap.Config.ARGB_8888, false)

        private fun clearHistory() {
            while (undoStack.isNotEmpty()) undoStack.removeFirst().recycle()
            while (redoStack.isNotEmpty()) redoStack.removeFirst().recycle()
        }

        private fun pushSnapshot(stack: ArrayDeque<Bitmap>, source: Bitmap) {
            stack.addLast(source.copy(Bitmap.Config.ARGB_8888, true))
            while (stack.size > MAX_UNDO_STEPS) stack.removeFirst().recycle()
        }

        private fun saveUndoSnapshot() {
            val current = maskBitmap ?: return
            pushSnapshot(undoStack, current)
            while (redoStack.isNotEmpty()) redoStack.removeFirst().recycle()
        }

        private fun updateImageRect(): Boolean {
            val image = bitmap ?: return false
            if (width <= 0 || height <= 0) return false
            val scale = minOf(width.toFloat() / image.width, height.toFloat() / image.height)
            val effectiveScale = scale * zoomFactor
            val drawWidth = image.width * effectiveScale
            val drawHeight = image.height * effectiveScale
            val maxPanX = (drawWidth - width).coerceAtLeast(0f) / 2f
            val maxPanY = (drawHeight - height).coerceAtLeast(0f) / 2f
            panX = panX.coerceIn(-maxPanX, maxPanX)
            panY = panY.coerceIn(-maxPanY, maxPanY)
            val left = (width - drawWidth) / 2f + panX
            val top = (height - drawHeight) / 2f + panY
            imageRect.set(left, top, left + drawWidth, top + drawHeight)
            return true
        }

        override fun onDraw(canvas: Canvas) {
            super.onDraw(canvas)
            val image = bitmap
            if (image == null || !updateImageRect()) {
                val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = Color.LTGRAY
                    textSize = 16f
                    textAlign = Paint.Align.CENTER
                }
                canvas.drawText("Open a photo to begin", width / 2f, height / 2f, paint)
                return
            }
            canvas.drawBitmap(image, null, imageRect, imagePaint)
            maskBitmap?.let { canvas.drawBitmap(it, null, imageRect, maskDisplayPaint) }
        }

        override fun onTouchEvent(event: MotionEvent): Boolean {
            val image = bitmap ?: return false
            if (!updateImageRect()) return false
            parent?.requestDisallowInterceptTouchEvent(true)

            if (event.actionMasked == MotionEvent.ACTION_POINTER_DOWN) {
                if (strokeActive) {
                    strokeActive = false
                    strokePaint.xfermode = null
                    val current = maskBitmap
                    if (current != null && undoStack.isNotEmpty()) {
                        current.recycle()
                        maskBitmap = undoStack.removeLast()
                        maskCanvas = Canvas(maskBitmap!!)
                    }
                }
                multiTouchActive = true
                lastGestureX = (event.getX(0) + event.getX(1)) / 2f
                lastGestureY = (event.getY(0) + event.getY(1)) / 2f
                invalidate()
            }

            scaleDetector.onTouchEvent(event)
            if (event.pointerCount >= 2 || multiTouchActive) {
                if (event.pointerCount >= 2 && event.actionMasked == MotionEvent.ACTION_MOVE) {
                    var centerX = 0f
                    var centerY = 0f
                    for (i in 0 until event.pointerCount) {
                        centerX += event.getX(i)
                        centerY += event.getY(i)
                    }
                    centerX /= event.pointerCount
                    centerY /= event.pointerCount
                    panX += centerX - lastGestureX
                    panY += centerY - lastGestureY
                    lastGestureX = centerX
                    lastGestureY = centerY
                    invalidate()
                }
                if (event.actionMasked == MotionEvent.ACTION_POINTER_UP ||
                    event.actionMasked == MotionEvent.ACTION_UP ||
                    event.actionMasked == MotionEvent.ACTION_CANCEL) {
                    multiTouchActive = false
                }
                return true
            }

            if (!updateImageRect()) return false
            val inside = imageRect.contains(event.x, event.y)
            val scaleX = image.width / imageRect.width()
            val scaleY = image.height / imageRect.height()
            val x = ((event.x - imageRect.left) * scaleX).coerceIn(0f, image.width.toFloat())
            val y = ((event.y - imageRect.top) * scaleY).coerceIn(0f, image.height.toFloat())

            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    if (!inside) return false
                    saveUndoSnapshot()
                    strokeActive = true
                    strokePaint.strokeWidth = brushSize
                    strokePaint.xfermode = if (eraserEnabled) PorterDuffXfermode(PorterDuff.Mode.CLEAR) else null
                    lastStrokeX = x
                    lastStrokeY = y
                    maskCanvas?.drawPoint(x, y, strokePaint)
                    invalidate()
                    return true
                }
                MotionEvent.ACTION_MOVE -> {
                    if (!strokeActive) return false
                    maskCanvas?.drawLine(lastStrokeX, lastStrokeY, x, y, strokePaint)
                    lastStrokeX = x
                    lastStrokeY = y
                    invalidate()
                    return true
                }
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                    if (!strokeActive) return false
                    strokeActive = false
                    strokePaint.xfermode = null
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

        private companion object {
            const val MAX_UNDO_STEPS = 2
        }
    }
}
