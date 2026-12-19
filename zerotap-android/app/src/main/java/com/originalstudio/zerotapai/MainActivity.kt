package com.originalstudio.zerotapai

import android.app.Activity
import android.app.AlertDialog
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.provider.OpenableColumns
import android.provider.Settings
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.text.InputType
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
    private lateinit var toolsPanel: LinearLayout
    private lateinit var toolsToggle: Button
    private lateinit var saveFileButton: Button
    private var currentDocumentUri: Uri? = null
    private var currentDocumentName: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val page = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(20), dp(24), dp(20), dp(24))
            setBackgroundColor(0xFF090B12.toInt())
        }

        val title = TextView(this).apply {
            text = "ZeroTap"
            textSize = 29f
            setTextColor(0xFF8AB8FF.toInt())
            setPadding(0, 0, 0, dp(2))
        }
        status = TextView(this).apply {
            text = "Private • Offline • No microphone"
            textSize = 12f
            setTextColor(0xFF9EACC0.toInt())
            setPadding(0, 0, 0, dp(18))
        }

        commandInput = EditText(this).apply {
            hint = "Tell ZeroTap what to do…"
            textSize = 16f
            setTextColor(0xFFFFFFFF.toInt())
            setHintTextColor(0xFF8793A5.toInt())
            inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_MULTI_LINE or InputType.TYPE_TEXT_FLAG_CAP_SENTENCES
            minLines = 3
            maxLines = 5
            gravity = Gravity.TOP or Gravity.START
            setPadding(dp(14), dp(13), dp(14), dp(13))
            background = android.graphics.drawable.GradientDrawable().apply {
                setColor(0xFF192333.toInt())
                cornerRadius = dp(14).toFloat()
                setStroke(dp(1), 0xFF34465F.toInt())
            }
        }

        val runButton = actionButton("Run") {
            runCommand(commandInput.text.toString())
        }.apply {
            textSize = 16f
            setPadding(0, dp(7), 0, dp(7))
        }

        toolsToggle = actionButton("Tools and setup  ▾") {
            setToolsExpanded(toolsPanel.visibility != View.VISIBLE)
        }
        toolsToggle.textSize = 13f

        toolsPanel = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            visibility = View.GONE
            setPadding(dp(10), dp(8), dp(10), dp(8))
            background = android.graphics.drawable.GradientDrawable().apply {
                setColor(0xFF111A27.toInt())
                cornerRadius = dp(14).toFloat()
                setStroke(dp(1), 0xFF29394F.toInt())
            }
        }

        rootFileTools@ run {
            toolsPanel.addView(actionButton("Read screen") { runCommand("read screen") })
            toolsPanel.addView(actionButton("Open Godot project file") { openProjectFile() })

            fileLabel = TextView(this).apply {
                text = "No project file open"
                textSize = 12f
                setTextColor(0xFFB9C7DA.toInt())
                setPadding(0, dp(8), 0, dp(4))
                visibility = View.GONE
            }
            toolsPanel.addView(fileLabel)

            fileEditor = EditText(this).apply {
                hint = "Selected file contents"
                setTextColor(0xFFFFFFFF.toInt())
                setHintTextColor(0xFF8793A5.toInt())
                gravity = Gravity.TOP or Gravity.START
                inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_MULTI_LINE
                setTextIsSelectable(true)
                setPadding(dp(12), dp(10), dp(12), dp(10))
                setBackgroundColor(0xFF151D2A.toInt())
                minLines = 5
                visibility = View.GONE
            }
            toolsPanel.addView(fileEditor, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(190)))

            saveFileButton = actionButton("Save file") { confirmSaveProjectFile() }.apply {
                visibility = View.GONE
            }
            toolsPanel.addView(saveFileButton)
            toolsPanel.addView(actionButton("Copy result") {
                val clipboard = getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                clipboard.setPrimaryClip(ClipData.newPlainText("ZeroTap screen text", output.text))
                toast("Copied")
            })
            toolsPanel.addView(actionButton("Enable screen controls") {
                startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                toast("Enable ZeroTap AI controls to show the floating assistant.")
            })
        }

        output = TextView(this).apply {
            text = "Ready. Try a supported action such as “open Godot” or “read screen”."
            textSize = 14f
            setTextColor(0xFFE5E9F2.toInt())
            setPadding(dp(14), dp(14), dp(14), dp(14))
            background = android.graphics.drawable.GradientDrawable().apply {
                setColor(0xFF111A27.toInt())
                cornerRadius = dp(14).toFloat()
            }
        }
        val resultScroll = ScrollView(this).apply {
            isFillViewport = true
            addView(output)
        }

        page.addView(title)
        page.addView(status)
        page.addView(commandInput, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
        page.addView(runButton, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
            topMargin = dp(10)
        })
        page.addView(toolsToggle, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
            topMargin = dp(8)
        })
        page.addView(toolsPanel, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
            topMargin = dp(4)
        })
        page.addView(resultScroll, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(190)).apply {
            topMargin = dp(12)
        })

        val outerScroll = ScrollView(this).apply {
            addView(page)
            clipToPadding = false
        }
        setContentView(outerScroll)
    }

    private fun setToolsExpanded(expanded: Boolean) {
        toolsPanel.visibility = if (expanded) View.VISIBLE else View.GONE
        toolsToggle.text = if (expanded) "Tools and setup  ▴" else "Tools and setup  ▾"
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
            fileLabel.visibility = View.VISIBLE
            fileEditor.visibility = View.VISIBLE
            saveFileButton.visibility = View.VISIBLE
            setToolsExpanded(true)
            output.text = "File opened. Review your changes, then confirm before saving."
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
        private const val MAX_TEXT_FILE_BYTES = 2 * 1024 * 1024
        private val TEXT_FILE_EXTENSIONS = setOf(
            "gd", "tscn", "tres", "godot", "cfg", "json", "txt", "md",
            "gdshader", "shader", "cs", "xml", "yml", "yaml", "properties"
        )
    }
}
