package com.originalstudio.zerotapai

import android.Manifest
import android.app.Activity
import android.app.AlertDialog
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.pm.PackageManager
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.provider.OpenableColumns
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.view.Gravity
import android.view.ViewGroup
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast
import java.io.ByteArrayOutputStream
import java.util.Locale

class MainActivity : Activity() {
    private lateinit var status: TextView
    private lateinit var output: TextView
    private lateinit var commandInput: EditText
    private lateinit var fileEditor: EditText
    private lateinit var fileLabel: TextView
    private var currentDocumentUri: Uri? = null
    private var currentDocumentName: String? = null
    private var speechRecognizer: SpeechRecognizer? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(22, 28, 22, 20)
            setBackgroundColor(0xFF090B12.toInt())
        }
        val title = TextView(this).apply {
            text = "ZEROTAP AI"
            textSize = 27f
            setTextColor(0xFF77A9FF.toInt())
            gravity = Gravity.CENTER
        }
        status = TextView(this).apply {
            text = "On-device assistant • No ZeroTap internet access"
            textSize = 13f
            setTextColor(0xFFB9C7DA.toInt())
            setPadding(0, 10, 0, 14)
        }
        commandInput = EditText(this).apply {
            hint = "Type a command: read screen, open Godot, tap Play, type ..."
            setTextColor(0xFFFFFFFF.toInt())
            setHintTextColor(0xFF8793A5.toInt())
            setSingleLine(false)
            minLines = 2
            setPadding(14, 12, 14, 12)
            setBackgroundColor(0xFF1A2230.toInt())
        }
        val scroll = ScrollView(this)
        output = TextView(this).apply {
            text = "Ready. Open ChatGPT or Gemini, then return here to read its visible response.\n\nCommands: read screen • open ChatGPT • open Gemini • open Godot • tap [label] • type [text] • swipe x1 y1 x2 y2"
            textSize = 14f
            setTextColor(0xFFE5E9F2.toInt())
            setPadding(12, 12, 12, 12)
        }
        scroll.addView(output)
        root.addView(title)
        root.addView(status)
        root.addView(commandInput, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
        root.addView(actionButton("Run typed command") { runCommand(commandInput.text.toString()) })
        root.addView(actionButton("Open Godot script / project file") { openProjectFile() })
        fileLabel = TextView(this).apply {
            text = "No project file open"
            textSize = 12f
            setTextColor(0xFFB9C7DA.toInt())
            setPadding(0, 8, 0, 4)
        }
        root.addView(fileLabel)
        fileEditor = EditText(this).apply {
            hint = "Selected file contents appear here. Review edits before saving."
            setTextColor(0xFFFFFFFF.toInt())
            setHintTextColor(0xFF8793A5.toInt())
            gravity = Gravity.TOP or Gravity.START
            setTextIsSelectable(true)
            setPadding(12, 10, 12, 10)
            setBackgroundColor(0xFF151D2A.toInt())
            minLines = 5
        }
        root.addView(fileEditor, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(190)))
        root.addView(actionButton("Save file (confirm before overwrite)") { confirmSaveProjectFile() })
        root.addView(actionButton("Read visible screen text") { runCommand("read screen") })
        root.addView(actionButton("Copy latest result") {
            val clipboard = getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
            clipboard.setPrimaryClip(ClipData.newPlainText("ZeroTap screen text", output.text))
            toast("Result copied")
        })
        root.addView(actionButton("Speak a command") { startVoiceInput() })
        root.addView(actionButton("Enable accessibility controls") {
            startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
        })
        root.addView(actionButton("Enable floating assistant") {
            startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
            toast("Enable ZeroTap AI controls. The floating ZT bubble appears when the service connects.")
        })
        root.addView(scroll, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))
        setContentView(root)
    }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()

    private fun openProjectFile() {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
        }
        startActivityForResult(intent, FILE_OPEN_REQUEST)
    }

    private fun confirmSaveProjectFile() {
        val uri = currentDocumentUri
        if (uri == null) {
            toast("Open a project file first.")
            return
        }
        AlertDialog.Builder(this)
            .setTitle("Overwrite selected file?")
            .setMessage("This writes the editor contents back to the selected file. Make sure you have reviewed the changes.")
            .setNegativeButton("Cancel", null)
            .setPositiveButton("Save file") { _, _ -> saveProjectFile(uri) }
            .show()
    }

    private fun saveProjectFile(uri: Uri) {
        try {
            contentResolver.openOutputStream(uri, "wt")?.bufferedWriter(Charsets.UTF_8)?.use {
                it.write(fileEditor.text.toString())
            } ?: throw IllegalStateException("The selected document cannot be written.")
            output.text = "Saved ${currentDocumentName ?: "selected project file"}."
            toast("File saved")
        } catch (error: Exception) {
            output.text = "Save failed: ${error.localizedMessage ?: "unknown error"}"
        }
    }

    private fun loadProjectFile(uri: Uri) {
        try {
            val name = queryDisplayName(uri)
            val extension = name.substringAfterLast('.', "").lowercase(Locale.ROOT)
            if (extension !in TEXT_FILE_EXTENSIONS) {
                throw IllegalArgumentException("Unsupported file type. Open a text project file such as .gd, .tscn, .tres, .cfg, .json or .gdshader.")
            }
            val bytes = readBoundedTextFile(uri)
            val contents = String(bytes, Charsets.UTF_8)
            if ('\u0000' in contents) {
                throw IllegalArgumentException("This appears to be a binary file, not editable text.")
            }
            currentDocumentUri = uri
            currentDocumentName = name
            fileEditor.setText(contents)
            fileLabel.text = "Editing: $name"
            output.text = "File opened. Review changes, then explicitly confirm before saving."
        } catch (error: Exception) {
            output.text = "Open failed: ${error.localizedMessage ?: "unknown error"}"
        }
    }

    private fun queryDisplayName(uri: Uri): String {
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
            if (cursor.moveToFirst()) {
                val column = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (column >= 0) cursor.getString(column)?.let { return it }
            }
        }
        return uri.lastPathSegment ?: "selected file"
    }

    private fun readBoundedTextFile(uri: Uri): ByteArray {
        val result = ByteArrayOutputStream()
        val input = contentResolver.openInputStream(uri)
            ?: throw IllegalStateException("The selected document cannot be read.")
        input.use { stream ->
            val buffer = ByteArray(8192)
            var total = 0
            while (true) {
                val count = stream.read(buffer)
                if (count < 0) break
                total += count
                if (total > MAX_TEXT_FILE_BYTES) {
                    throw IllegalArgumentException("For safety, ZeroTap opens text files up to 2 MB.")
                }
                result.write(buffer, 0, count)
            }
        }
        return result.toByteArray()
    }

    private fun actionButton(label: String, action: () -> Unit) = Button(this).apply {
        text = label
        isAllCaps = false
        setOnClickListener { action() }
    }

    private fun startVoiceInput() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
            toast("Offline voice commands require Android 12 or newer. Typed commands remain available.")
            return
        }
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), AUDIO_PERMISSION_REQUEST)
            return
        }
        startOnDeviceVoiceRecognition()
    }

    private fun startOnDeviceVoiceRecognition() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
            !SpeechRecognizer.isOnDeviceRecognitionAvailable(this)) {
            output.text = "No on-device speech recognizer is installed. ZeroTap will not use an online speech service."
            return
        }
        try {
            speechRecognizer?.destroy()
            speechRecognizer = SpeechRecognizer.createOnDeviceSpeechRecognizer(this).apply {
                setRecognitionListener(object : RecognitionListener {
                    override fun onReadyForSpeech(params: Bundle?) { status.text = "Listening on device…" }
                    override fun onBeginningOfSpeech() { status.text = "Listening…" }
                    override fun onRmsChanged(rmsdB: Float) { }
                    override fun onBufferReceived(buffer: ByteArray?) { }
                    override fun onEndOfSpeech() { status.text = "Processing speech on device…" }
                    override fun onError(error: Int) {
                        output.text = "Offline speech recognition failed (code $error). No network fallback was used."
                        speechRecognizer?.destroy()
                        speechRecognizer = null
                    }
                    override fun onResults(results: Bundle?) {
                        val spoken = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull()
                        speechRecognizer?.destroy()
                        speechRecognizer = null
                        if (!spoken.isNullOrBlank()) runCommand(spoken)
                        else output.text = "No command was recognised."
                    }
                    override fun onPartialResults(partialResults: Bundle?) { }
                    override fun onEvent(eventType: Int, params: Bundle?) { }
                })
            }
            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, Locale.getDefault())
                putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
            }
            speechRecognizer?.startListening(intent)
        } catch (error: Exception) {
            speechRecognizer?.destroy()
            speechRecognizer = null
            output.text = "On-device voice unavailable: ${error.localizedMessage ?: "unknown error"}"
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == AUDIO_PERMISSION_REQUEST) {
            if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
                startOnDeviceVoiceRecognition()
            } else {
                toast("Microphone permission is needed for voice commands.")
            }
        }
    }

    override fun onDestroy() {
        speechRecognizer?.destroy()
        speechRecognizer = null
        super.onDestroy()
    }

    @Deprecated("Legacy activity result used for broad Android compatibility")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == FILE_OPEN_REQUEST && resultCode == RESULT_OK) {
            val uri = data?.data
            if (uri != null) {
                try { contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION) } catch (_: SecurityException) { }
                loadProjectFile(uri)
            }
        }
    }

    private fun runCommand(raw: String) {
        val text = raw.trim()
        if (text.isEmpty()) return
        status.text = "Command: $text"
        val service = ZeroTapAccessibilityService.instance
        when {
            text.equals("read screen", true) || text.equals("read this screen", true) -> {
                output.text = service?.readVisibleText() ?: "Enable ZeroTap accessibility controls first."
            }
            text.startsWith("type ", true) -> {
                val value = text.substringAfter(' ')
                val ok = service?.typeIntoFocusedField(value) == true
                output.text = if (ok) "Text entered into the focused field." else "No editable field is focused. Focus a text field before opening the floating panel, then type from the panel."
            }
            text.startsWith("tap ", true) || text.startsWith("click ", true) -> {
                val label = text.substringAfter(' ')
                val ok = service?.clickVisibleText(label) == true
                output.text = if (ok) "Tapped: $label" else "Couldn't find an accessible control named: $label"
            }
            text.startsWith("swipe ", true) -> {
                val values = text.substringAfter(' ').split(Regex("[,\\s]+")).mapNotNull { it.toFloatOrNull() }
                val ok = values.size == 4 && service?.swipe(values[0], values[1], values[2], values[3]) == true
                output.text = if (ok) "Swipe gesture sent." else "Use: swipe x1 y1 x2 y2 (screen pixel coordinates)."
            }
            text.equals("go back", true) || text.equals("back", true) ->
                output.text = if (service?.performGlobalAction(android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_BACK) == true) "Went back." else "Enable accessibility controls first."
            text.equals("go home", true) || text.equals("home", true) ->
                output.text = if (service?.performGlobalAction(android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_HOME) == true) "Went home." else "Enable accessibility controls first."
            text.startsWith("open ", true) || text.startsWith("switch to ", true) ->
                openApp(text.substringAfter(if (text.startsWith("switch to ", true)) "switch to " else "open ", missingDelimiterValue = "").trim())
            else -> output.text = "Commands: read screen, open ChatGPT, open Gemini, open Godot, tap [label], type [text], swipe x1 y1 x2 y2, go back, go home."
        }
    }

    private fun openApp(label: String) {
        val wanted = when (label.lowercase(Locale.ROOT)) {
            "gpt", "chat gpt", "openai" -> "chatgpt"
            "google ai", "gemini ai" -> "gemini"
            else -> label.lowercase(Locale.ROOT)
        }
        val pm = packageManager
        val candidates = pm.getInstalledApplications(0)
        val match = candidates.firstOrNull {
            val appLabel = pm.getApplicationLabel(it).toString().lowercase(Locale.ROOT)
            appLabel == wanted || appLabel.contains(wanted)
        }
        val launch = match?.let { pm.getLaunchIntentForPackage(it.packageName) }
        if (launch != null) {
            launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(launch)
            output.text = "Opened ${pm.getApplicationLabel(match!!)}. Return to ZeroTap to read the screen."
        } else output.text = "Couldn't find an installed app matching '$label'."
    }

    private fun toast(message: String) = Toast.makeText(this, message, Toast.LENGTH_LONG).show()

    companion object {
        private const val FILE_OPEN_REQUEST = 4103
        private const val AUDIO_PERMISSION_REQUEST = 4104
        private const val MAX_TEXT_FILE_BYTES = 2 * 1024 * 1024
        private val TEXT_FILE_EXTENSIONS = setOf(
            "gd", "tscn", "tres", "godot", "cfg", "json", "txt", "md",
            "gdshader", "shader", "cs", "xml", "yml", "yaml", "properties"
        )
    }
}
