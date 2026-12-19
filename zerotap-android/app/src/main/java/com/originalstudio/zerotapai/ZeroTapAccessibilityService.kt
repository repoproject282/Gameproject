package com.originalstudio.zerotapai

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.GestureDescription
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Intent
import androidx.core.content.FileProvider
import android.graphics.Path
import android.graphics.Bitmap
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.view.Display
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.view.Gravity
import android.view.WindowManager
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.TextView
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.Executors

/**
 * User-enabled Android accessibility bridge.
 * Screen text is queried only on demand; no background capture or upload.
 * The accessibility overlay lets the user read and act on another app without
 * switching away from ChatGPT, Gemini, or Godot.
 */
class ZeroTapAccessibilityService : AccessibilityService() {
    private var windowManager: WindowManager? = null
    private var bubble: TextView? = null
    private var panel: LinearLayout? = null
    private var panelResult: TextView? = null
    private var typeInput: EditText? = null
    private var tapInput: EditText? = null
    private var focusedTargetInput: AccessibilityNodeInfo? = null
    private var panelLayoutParams: WindowManager.LayoutParams? = null
    private val textRecognizer by lazy { TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS) }
    private val visionExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var visionBusy = false
    private var chatGptActive = false
    private var chatGptPackageName: String? = null
    private var chatGptPrompt = ""
    private var chatGptStartedAt = 0L
    private var chatGptLastSnapshot = ""
    private var chatGptStablePolls = 0
    private var chatGptPolls = 0
    private var chatGptResultCallback: ((String) -> Unit)? = null

    override fun onServiceConnected() {
        instance = this
        showFloatingAssistant()
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        // Only inspect UI changes while the user-started ChatGPT delegation is active.
        if (chatGptActive && event?.packageName?.toString() == chatGptPackageName) {
            mainHandler.removeCallbacks(chatGptPollRunnable)
            mainHandler.postDelayed(chatGptPollRunnable, 900)
        }
    }
    override fun onInterrupt() { }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()

    private fun showFloatingAssistant() {
        if (bubble != null) return
        windowManager = getSystemService(WINDOW_SERVICE) as WindowManager
        val chip = TextView(this).apply {
            text = "ZT"
            textSize = 17f
            setTextColor(0xFFFFFFFF.toInt())
            gravity = Gravity.CENTER
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(0xFF246BCE.toInt())
                setStroke(dp(2), 0xFFB8D7FF.toInt())
            }
            setOnClickListener { showPanel() }
        }
        val params = WindowManager.LayoutParams(
            dp(54), dp(54),
            WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.END
            x = dp(12)
            y = dp(170)
        }
        windowManager?.addView(chip, params)
        bubble = chip
    }

    private fun showPanel() {
        if (panel != null) return
        rememberFocusedInput()
        bubble?.let { windowManager?.removeView(it) }
        bubble = null

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(14), dp(12), dp(14), dp(12))
            background = GradientDrawable().apply {
                setColor(0xF0182030.toInt())
                cornerRadius = dp(18).toFloat()
                setStroke(dp(1), 0xFF568BD2.toInt())
            }
        }
        val header = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        header.addView(TextView(this).apply {
            text = "ZEROTAP"
            textSize = 16f
            setTextColor(0xFF8DBBFF.toInt())
        }, LinearLayout.LayoutParams(0, dp(42), 1f))
        header.addView(makeButton("×") { hidePanel() })
        root.addView(header)

        typeInput = EditText(this).apply {
            hint = "What would you like me to do?"
            textSize = 16f
            setTextColor(0xFFFFFFFF.toInt())
            setHintTextColor(0xFF9AAAC0.toInt())
            setBackgroundColor(0xFF29364A.toInt())
            minLines = 2
            maxLines = 4
            gravity = Gravity.TOP or Gravity.START
            setPadding(dp(12), dp(10), dp(12), dp(10))
            imeOptions = android.view.inputmethod.EditorInfo.IME_ACTION_DONE
            setOnEditorActionListener { _, actionId, _ ->
                if (actionId == android.view.inputmethod.EditorInfo.IME_ACTION_DONE) {
                    runPanelCommand()
                    true
                } else false
            }
        }
        root.addView(typeInput, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT
        ).apply { topMargin = dp(8) })

        root.addView(makeButton("Run") { runPanelCommand() }.apply {
            textSize = 15f
        }, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT, dp(48)
        ).apply { topMargin = dp(8) })

        panelResult = TextView(this).apply {
            text = "Try: “Read this screen” or “Open Godot”."
            textSize = 13f
            setTextColor(0xFFE4EAF4.toInt())
            setPadding(dp(2), dp(10), dp(2), dp(4))
        }
        root.addView(panelResult)

        val params = WindowManager.LayoutParams(
            dp(320), WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.END
            x = dp(8)
            y = dp(130)
        }
        windowManager?.addView(root, params)
        panel = root
        panelLayoutParams = params
    }

    private fun runPanelCommand() {
        val request = typeInput?.text?.toString()?.trim().orEmpty()
        if (request.isBlank()) {
            panelResult?.text = "Type a request first."
            return
        }

        // Explicit GPT requests always use the ChatGPT handoff. Do not let the
        // local model reduce a full sentence to open_app/read_screen and lose the task.
        val asksForChatGpt = Regex(
            "\\b(open|use|ask|tell|send to|talk to|switch to)\\b.{0,32}\\b(chat ?gpt|gpt|chatgpt)\\b|\\b(chat ?gpt|gpt|chatgpt)\\b.{0,32}\\b(continue|help|look|read|analyse|analyze|fix|improve|do)\\b",
            RegexOption.IGNORE_CASE
        ).containsMatchIn(request)
        if (asksForChatGpt) {
            val prompt = buildString {
                append("Please carry out this user instruction using the current conversation context: ")
                append(request)
                append("\n\nYou are assisting through ZeroTap on Android. Proceed autonomously with sensible assumptions; do not ask the user for advice or choices. Inspect the attached current-screen image if present. For Godot work, provide concrete targeted changes and the exact next action. If code changes are appropriate, provide a complete patch or replacement section.")
            }
            analyseScreenThenAskChatGpt(prompt)
            return
        }

        val screenRequest = Regex(
            ".*\\b(read|look at|describe|explain|what is on|what's on|analyse|analyze|understand)\\b.*\\b(screen|this|here|display)\\b.*",
            RegexOption.IGNORE_CASE
        ).matches(request) || request.equals("read screen", true) ||
            request.equals("read this app", true) || request.equals("what is on my screen", true)

        if (screenRequest) {
            if (LocalLanguageModel.active != null) readScreenWithVision()
            else readScreenWithOcr()
            return
        }

        val model = LocalLanguageModel.active
        if (model == null) {
            panelResult?.text = when {
                request.startsWith("type ", true) -> {
                    val value = request.substringAfter(' ')
                    if (typeIntoFocusedField(value)) "Text entered." else "Focus a text field before opening ZeroTap."
                }
                request.startsWith("tap ", true) || request.startsWith("click ", true) -> {
                    val label = request.substringAfter(' ')
                    if (clickVisibleText(label)) "Tapped $label." else "Couldn't find $label."
                }
                request.equals("back", true) || request.equals("go back", true) -> {
                    performGlobalAction(GLOBAL_ACTION_BACK)
                    "Went back."
                }
                else -> "Import the local AI model to understand full English requests."
            }
            return
        }
        if (visionBusy) {
            panelResult?.text = "ZeroTap is already working. Please wait."
            return
        }
        visionBusy = true
        panelResult?.text = "Thinking on this phone…"
        visionExecutor.execute {
            try {
                val raw = model.understand(request)
                val json = raw.substring(raw.indexOf('{'), raw.lastIndexOf('}') + 1)
                val plan = org.json.JSONObject(json)
                val actions = plan.optJSONArray("actions") ?: org.json.JSONArray()
                val results = mutableListOf<String>()
                val reply = plan.optString("reply", "").trim()
                for (i in 0 until actions.length()) {
                    val action = actions.optJSONObject(i) ?: continue
                    when (action.optString("type")) {
                        "read_screen" -> results.add(readVisibleText())
                        "type_text" -> {
                            val value = action.optString("text")
                            results.add(if (typeIntoFocusedField(value)) "Text entered." else "No focused text field found.")
                        }
                        "tap_control" -> {
                            val label = action.optString("label")
                            results.add(if (clickVisibleText(label)) "Tapped $label." else "Couldn't find $label.")
                        }
                        "go_back" -> {
                            performGlobalAction(GLOBAL_ACTION_BACK)
                            results.add("Went back.")
                        }
                        "go_home" -> {
                            performGlobalAction(GLOBAL_ACTION_HOME)
                            results.add("Went home.")
                        }
                        "ask_chatgpt" -> {
                            val prompt = action.optString("prompt").ifBlank {
                                "Help with this Godot development request: $request. Make reasonable assumptions and provide concrete technical feedback and code. Do not ask the user to make design decisions."
                            }
                            mainHandler.post {
                                visionBusy = false
                                startChatGptTask(prompt)
                            }
                            return@execute
                        }
                "open_app" -> {
                            val wanted = action.optString("app")
                            val apps = packageManager.getInstalledApplications(0)
                            val match = apps.firstOrNull {
                                packageManager.getApplicationLabel(it).toString().contains(wanted, true)
                            }
                            val launch = match?.let { packageManager.getLaunchIntentForPackage(it.packageName) }
                            if (launch != null) {
                                launch.addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)
                                startActivity(launch)
                                results.add("Opened $wanted.")
                            } else results.add("Couldn't find app $wanted.")
                        }
                        "respond" -> results.add(action.optString("text"))
                    }
                }
                val answer = (listOf(reply) + results).filter { it.isNotBlank() }
                    .joinToString("\\n\\n").ifBlank { "I'm not sure what action to take." }
                mainHandler.post {
                    visionBusy = false
                    panelResult?.text = answer.take(10000)
                }
            } catch (error: Exception) {
                mainHandler.post {
                    visionBusy = false
                    panelResult?.text = "Couldn't understand that: ${error.localizedMessage ?: "unknown error"}"
                }
            }
        }
    }

    /**
     * Sends the user's Run request to the installed ChatGPT app through Android
     * accessibility. No API, API key, internet permission or ZeroTap network
     * request is used. Reading is limited to this explicitly started session.
     */
    fun delegateToChatGpt(prompt: String, onComplete: ((String) -> Unit)? = null) {
        mainHandler.post { startChatGptTask(prompt, onComplete) }
    }

    private fun startChatGptTask(prompt: String, onComplete: ((String) -> Unit)? = null, attachCurrentScreen: Boolean = true) {
        if (chatGptActive) {
            val message = "Already waiting for ChatGPT to finish."
            panelResult?.text = message
            onComplete?.invoke(message)
            return
        }
        val app = packageManager.getInstalledApplications(0).firstOrNull {
            packageManager.getApplicationLabel(it).toString().contains("ChatGPT", true)
        }
        val launch = app?.let { packageManager.getLaunchIntentForPackage(it.packageName) }
        if (app == null || launch == null) {
            val message = "ChatGPT isn't installed. Install and sign in to the ChatGPT app first."
            panelResult?.text = message
            onComplete?.invoke(message)
            return
        }

        chatGptActive = true
        chatGptPackageName = app.packageName
        chatGptPrompt = prompt.take(20000)
        chatGptResultCallback = onComplete
        chatGptStartedAt = System.currentTimeMillis()
        chatGptLastSnapshot = ""
        chatGptStablePolls = 0
        chatGptPolls = 0
        panelResult?.text = "Opening ChatGPT and sending your task…"

        // Hide the floating panel so it cannot cover ChatGPT's message box or Send button.
        panel?.let { windowManager?.removeView(it) }
        panel = null
        panelLayoutParams = null
        panelResult = null
        typeInput = null
        tapInput = null
        bubble?.let { windowManager?.removeView(it) }
        bubble = null

        if (attachCurrentScreen) {
            captureAndShareScreenToChatGpt(app.packageName)
        } else {
            try {
                launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                startActivity(launch)
                mainHandler.postDelayed({ enterChatGptPrompt(0) }, 2200)
            } catch (error: Exception) {
                finishChatGptTask("Couldn't open ChatGPT: ${error.localizedMessage ?: "unknown error"}")
            }
        }
    }


    // Screen capture and vision analysis stay on-device. ChatGPT receives text only.
    private fun analyseScreenThenAskChatGpt(prompt: String) {
        val model = LocalLanguageModel.active
        if (model == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            val reason = if (model == null) "The local vision model is not loaded." else "Screen capture requires Android 11 or newer."
            startChatGptTask("$prompt\\n\\nZeroTap could not analyse the screen: $reason", attachCurrentScreen = false)
            return
        }
        if (visionBusy) {
            panelResult?.text = "ZeroTap is already analysing the screen."
            return
        }
        visionBusy = true
        panelResult?.text = "ZeroTap is analysing your screen privately…"
        val panelView = panel
        val savedParams = panelLayoutParams
        if (panelView != null) windowManager?.removeView(panelView)
        takeScreenshot(Display.DEFAULT_DISPLAY, mainExecutor, object : TakeScreenshotCallback {
            override fun onSuccess(screenshot: ScreenshotResult) {
                var source: Bitmap? = null
                try {
                    val hardware = Bitmap.wrapHardwareBuffer(screenshot.hardwareBuffer, screenshot.colorSpace)
                    try { source = hardware?.copy(Bitmap.Config.ARGB_8888, false) }
                    finally {
                        hardware?.recycle()
                        screenshot.hardwareBuffer.close()
                    }
                    restorePanelAfterCapture(panelView, savedParams)
                    val bitmap = source ?: throw IllegalStateException("Could not prepare screenshot.")
                    val scale = minOf(1f, 1600f / maxOf(bitmap.width, bitmap.height).toFloat())
                    val prepared = if (scale < 1f) Bitmap.createScaledBitmap(
                        bitmap, (bitmap.width * scale).toInt().coerceAtLeast(1),
                        (bitmap.height * scale).toInt().coerceAtLeast(1), true
                    ) else bitmap
                    if (prepared !== bitmap) bitmap.recycle()
                    val bytes = ByteArrayOutputStream().use { output ->
                        if (!prepared.compress(Bitmap.CompressFormat.JPEG, 86, output)) throw IllegalStateException("Could not encode screenshot.")
                        output.toByteArray()
                    }
                    prepared.recycle()
                    visionExecutor.execute {
                        try {
                            val description = model.describeImage(
                                bytes,
                                "You are ZeroTap's private on-device screen reader. Describe the visible app, important text, controls, errors, editor state and task context accurately. Do not guess."
                            ).trim().ifBlank { "No reliable screen description was produced." }
                            mainHandler.post {
                                visionBusy = false
                                startChatGptTask(
                                    "$prompt\\n\\nSCREEN ANALYSIS BY ZEROTAP (processed locally; screenshot not sent):\\n$description",
                                    attachCurrentScreen = false
                                )
                            }
                        } catch (error: Exception) {
                            mainHandler.post {
                                visionBusy = false
                                startChatGptTask(
                                    "$prompt\\n\\nZeroTap local screen analysis failed: ${error.localizedMessage ?: "unknown error"}. Proceed without screen description.",
                                    attachCurrentScreen = false
                                )
                            }
                        }
                    }
                } catch (error: Exception) {
                    source?.recycle()
                    restorePanelAfterCapture(panelView, savedParams)
                    visionBusy = false
                    startChatGptTask("$prompt\\n\\nZeroTap could not capture the screen: ${error.localizedMessage ?: "unknown error"}.", attachCurrentScreen = false)
                }
            }
            override fun onFailure(errorCode: Int) {
                restorePanelAfterCapture(panelView, savedParams)
                visionBusy = false
                startChatGptTask("$prompt\\n\\nZeroTap screen capture failed ($errorCode).", attachCurrentScreen = false)
            }
        })
    }

    // Captures the screen after the user explicitly presses Run, then shares
    // the image to the installed ChatGPT app. ZeroTap itself makes no network request.
    private fun captureAndShareScreenToChatGpt(packageName: String) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            openChatGptWithoutImage(packageName, "Automatic screen sharing needs Android 11 or newer.")
            return
        }
        takeScreenshot(Display.DEFAULT_DISPLAY, mainExecutor, object : TakeScreenshotCallback {
            override fun onSuccess(screenshot: ScreenshotResult) {
                var bitmap: Bitmap? = null
                try {
                    val hardware = Bitmap.wrapHardwareBuffer(screenshot.hardwareBuffer, screenshot.colorSpace)
                    try {
                        bitmap = hardware?.copy(Bitmap.Config.ARGB_8888, false)
                    } finally {
                        hardware?.recycle()
                        screenshot.hardwareBuffer.close()
                    }
                    val captured = bitmap ?: throw IllegalStateException("Screenshot could not be prepared.")
                    val directory = File(cacheDir, "screen-share")
                    if (!directory.exists() && !directory.mkdirs()) {
                        throw IllegalStateException("Could not create the screenshot cache.")
                    }
                    val imageFile = File(directory, "current-screen.jpg")
                    FileOutputStream(imageFile).use { stream ->
                        if (!captured.compress(Bitmap.CompressFormat.JPEG, 88, stream)) {
                            throw IllegalStateException("Screenshot encoding failed.")
                        }
                    }
                    captured.recycle()
                    bitmap = null
                    val imageUri = FileProvider.getUriForFile(
                        this@ZeroTapAccessibilityService,
                        "${this@ZeroTapAccessibilityService.packageName}.fileprovider",
                        imageFile
                    )
                    val shareIntent = Intent(Intent.ACTION_SEND).apply {
                        type = "image/jpeg"
                        putExtra(Intent.EXTRA_STREAM, imageUri)
                        clipData = ClipData.newUri(contentResolver, "Current screen", imageUri)
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        setPackage(packageName)
                    }
                    startActivity(shareIntent)
                    // ChatGPT opens the shared image first; then ZeroTap enters the
                    // engineering prompt into its composer and sends the combined request.
                    mainHandler.postDelayed({ enterChatGptPrompt(0) }, 3200)
                } catch (error: Exception) {
                    bitmap?.recycle()
                    openChatGptWithoutImage(
                        packageName,
                        "Could not attach the screen image (${error.localizedMessage ?: "unknown error"}). Sending text only."
                    )
                }
            }

            override fun onFailure(errorCode: Int) {
                openChatGptWithoutImage(packageName, "Screen capture failed ($errorCode). Sending text only.")
            }
        })
    }

    private fun openChatGptWithoutImage(packageName: String, reason: String) {
        try {
            val launch = packageManager.getLaunchIntentForPackage(packageName)
                ?: throw IllegalStateException("ChatGPT launch activity unavailable.")
            launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            startActivity(launch)
            mainHandler.postDelayed({ enterChatGptPrompt(0) }, 2200)
        } catch (error: Exception) {
            finishChatGptTask("Couldn't open ChatGPT: ${error.localizedMessage ?: reason}")
        }
    }

    private fun chatGptRoot(): AccessibilityNodeInfo? {
        val root = rootInActiveWindow ?: return null
        return if (root.packageName?.toString() == chatGptPackageName) root else {
            root.recycle()
            null
        }
    }

    private fun findEditableNode(node: AccessibilityNodeInfo?): AccessibilityNodeInfo? {
        if (node == null) return null
        if (node.isEditable && node.isVisibleToUser && node.isEnabled) return node
        for (index in 0 until node.childCount) {
            val found = findEditableNode(node.getChild(index))
            if (found != null) return found
        }
        return null
    }

    private fun findChatGptSendNode(node: AccessibilityNodeInfo?): AccessibilityNodeInfo? {
        if (node == null) return null
        val text = node.text?.toString().orEmpty()
        val description = node.contentDescription?.toString().orEmpty()
        val resource = node.viewIdResourceName.orEmpty()
        val label = "$text $description $resource".lowercase()
        val looksLikeSend = label.contains("send") || label.contains("submit")
        if (looksLikeSend && node.isEnabled && node.isVisibleToUser) {
            if (node.isClickable || node.actionList.any { it.id == AccessibilityNodeInfo.ACTION_CLICK }) {
                return node
            }
            var parent = node.parent
            while (parent != null) {
                if (parent.isClickable && parent.isEnabled && parent.isVisibleToUser) return parent
                val next = parent.parent
                parent.recycle()
                parent = next
            }
        }
        for (index in 0 until node.childCount) {
            val found = findChatGptSendNode(node.getChild(index))
            if (found != null) return found
        }
        return null
    }

    private fun enterChatGptPrompt(attempt: Int) {
        if (!chatGptActive) return
        val root = chatGptRoot()
        val editor = findEditableNode(root)
        if (editor == null) {
            root?.recycle()
            if (attempt >= 18) {
                finishChatGptTask("ChatGPT opened, but its message box wasn't available. Make sure you're signed in and the chat screen has loaded.")
            } else {
                mainHandler.postDelayed({ enterChatGptPrompt(attempt + 1) }, 1100)
            }
            return
        }

        val args = Bundle().apply {
            putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, chatGptPrompt)
        }
        val typed = editor.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, args)
        if (!typed) {
            root?.recycle()
            finishChatGptTask("ChatGPT's message box did not accept the task text.")
            return
        }
        mainHandler.postDelayed({
            if (!chatGptActive) return@postDelayed
            val currentRoot = chatGptRoot()
            val send = findChatGptSendNode(currentRoot)
            var clicked = send?.performAction(AccessibilityNodeInfo.ACTION_CLICK) == true
            send?.recycle()
            currentRoot?.recycle()

            // ChatGPT's send icon can be absent from the accessibility tree on
            // some app versions. First try the keyboard's semantic Enter action.
            if (!clicked && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val retryRoot = chatGptRoot()
                val retryEditor = findEditableNode(retryRoot)
                clicked = retryEditor?.performAction(AccessibilityNodeInfo.ACTION_IME_ENTER) == true
                retryEditor?.recycle()
                retryRoot?.recycle()
            }

            // Re-query after IME submission; the UI may have changed.
            if (!clicked) {
                val finalRoot = chatGptRoot()
                val finalSend = findChatGptSendNode(finalRoot)
                clicked = finalSend?.performAction(AccessibilityNodeInfo.ACTION_CLICK) == true
                finalSend?.recycle()
                finalRoot?.recycle()
            }
            if (clicked) {
                chatGptStartedAt = System.currentTimeMillis()
                mainHandler.postDelayed(chatGptPollRunnable, 1800)
            } else {
                finishChatGptTask("I entered your message, but Android did not expose ChatGPT's Send control or Enter action. The draft is still open; please tap Send manually.")
            }
        }, 900)
        root?.recycle()
    }

    private val chatGptPollRunnable = object : Runnable {
        override fun run() {
            if (!chatGptActive) return
            chatGptPolls++
            if (chatGptPolls > 150 || System.currentTimeMillis() - chatGptStartedAt > 180_000L) {
                finishChatGptTask("ChatGPT hasn't finished within three minutes. Its screen is left open; try Run again when it has answered.")
                return
            }

            val root = chatGptRoot()
            if (root == null) {
                mainHandler.postDelayed(this, 1200)
                return
            }
            val lines = linkedSetOf<String>()
            fun collect(node: AccessibilityNodeInfo?) {
                if (node == null || lines.size >= 350) return
                node.text?.toString()?.trim()?.takeIf { it.isNotEmpty() }?.let { lines.add(it) }
                node.contentDescription?.toString()?.trim()?.takeIf { it.isNotEmpty() }?.let { lines.add(it) }
                for (index in 0 until node.childCount) collect(node.getChild(index))
            }
            collect(root)
            root.recycle()

            val snapshot = lines.joinToString("\n").take(18000)
            val lower = snapshot.lowercase()
            val generating = lower.contains("stop generating") ||
                lower.contains("stop response") || lower.contains("stop streaming")
            val elapsed = System.currentTimeMillis() - chatGptStartedAt
            if (!generating && elapsed >= 9000L && snapshot.length > chatGptPrompt.length + 25) {
                if (snapshot == chatGptLastSnapshot) chatGptStablePolls++ else chatGptStablePolls = 0
                if (chatGptStablePolls >= 3) {
                    finishChatGptTask(snapshot)
                    return
                }
            } else {
                chatGptStablePolls = 0
            }
            chatGptLastSnapshot = snapshot
            mainHandler.postDelayed(this, 1500)
        }
    }

    private fun finishChatGptTask(result: String) {
        if (!chatGptActive) return
        chatGptActive = false
        mainHandler.removeCallbacks(chatGptPollRunnable)
        chatGptPackageName = null
        chatGptPrompt = ""
        val callback = chatGptResultCallback
        chatGptResultCallback = null
        showFloatingAssistant()
        if (callback != null) {
            // Bring ZeroTap back so its open Godot-file preview can be presented
            // after ChatGPT has finished. The callback runs on the service main thread.
            val returnIntent = Intent(this, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            }
            startActivity(returnIntent)
            mainHandler.postDelayed({ callback(result.take(18000)) }, 700)
        } else {
            showPanel()
            panelResult?.text = result.take(14000)
        }
    }

    private fun makeButton(label: String, action: () -> Unit) = Button(this).apply {
        text = label
        textSize = 11f
        isAllCaps = false
        setOnClickListener { action() }
    }

    private fun hidePanel() {
        panel?.let { windowManager?.removeView(it) }
        panel = null
        panelLayoutParams = null
        panelResult = null
        typeInput = null
        tapInput = null
        focusedTargetInput?.recycle()
        focusedTargetInput = null
        showFloatingAssistant()
    }

    /**
     * Captures the current display only after the user presses the OCR button.
     * ML Kit's bundled Latin model performs recognition locally on this device.
     */
    private fun readScreenWithOcr() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            panelResult?.text = "On-device screen OCR requires Android 11 or newer."
            return
        }
        panelResult?.text = "Reading screen locally…"
        val panelView = panel
        val savedParams = panelLayoutParams
        if (panelView != null) windowManager?.removeView(panelView)
        takeScreenshot(Display.DEFAULT_DISPLAY, mainExecutor, object : TakeScreenshotCallback {
            override fun onSuccess(screenshot: ScreenshotResult) {
                val hardware = Bitmap.wrapHardwareBuffer(screenshot.hardwareBuffer, screenshot.colorSpace)
                val bitmap = hardware?.copy(Bitmap.Config.ARGB_8888, false)
                hardware?.recycle()
                screenshot.hardwareBuffer.close()
                restorePanelAfterCapture(panelView, savedParams)
                if (bitmap == null) {
                    panelResult?.text = "Couldn't prepare the screen image for OCR."
                    return
                }
                textRecognizer.process(InputImage.fromBitmap(bitmap, 0))
                    .addOnSuccessListener { result ->
                        val recognized = result.text.trim()
                        panelResult?.text = if (recognized.isNotEmpty()) recognized.take(12000)
                        else "No text detected on this screen."
                    }
                    .addOnFailureListener { error ->
                        panelResult?.text = "Offline OCR failed: ${error.localizedMessage ?: "unknown error"}"
                    }
                    .addOnCompleteListener { bitmap.recycle() }
            }

            override fun onFailure(errorCode: Int) {
                restorePanelAfterCapture(panelView, savedParams)
                panelResult?.text = "Android couldn't capture this screen (error $errorCode). Check that screen capture is allowed."
            }
        })
    }

    /**
     * Captures the display only after the user presses the visual-analysis button.
     * The screenshot is compressed in memory and sent to the already-loaded local
     * multimodal model. It is never written to disk or sent over the network.
     */
    private fun readScreenWithVision() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            panelResult?.text = "On-device screen capture requires Android 11 or newer."
            return
        }
        val model = LocalLanguageModel.active
        if (model == null) {
            panelResult?.text = "Import Gemma 4 E2B in ZeroTap → Tools first."
            return
        }
        if (visionBusy) {
            panelResult?.text = "ZeroTap is already analysing a screenshot."
            return
        }

        visionBusy = true
        panelResult?.text = "Capturing screen for private on-device analysis…"
        val panelView = panel
        val savedParams = panelLayoutParams
        if (panelView != null) windowManager?.removeView(panelView)

        takeScreenshot(Display.DEFAULT_DISPLAY, mainExecutor, object : TakeScreenshotCallback {
            override fun onSuccess(screenshot: ScreenshotResult) {
                var sourceBitmap: Bitmap? = null
                try {
                    val hardwareBuffer = screenshot.hardwareBuffer
                    try {
                        val hardwareBitmap = Bitmap.wrapHardwareBuffer(hardwareBuffer, screenshot.colorSpace)
                        sourceBitmap = hardwareBitmap?.copy(Bitmap.Config.ARGB_8888, false)
                        hardwareBitmap?.recycle()
                    } finally {
                        hardwareBuffer.close()
                    }
                    restorePanelAfterCapture(panelView, savedParams)

                    val source = sourceBitmap
                    if (source == null) {
                        visionBusy = false
                        panelResult?.text = "Couldn't prepare the screenshot for local AI."
                        return
                    }

                    // Keep the screenshot detailed enough for UI text while limiting memory use.
                    val longestSide = maxOf(source.width, source.height)
                    val scale = minOf(1f, 1600f / longestSide.toFloat())
                    val prepared = if (scale < 1f) {
                        Bitmap.createScaledBitmap(
                            source,
                            (source.width * scale).toInt().coerceAtLeast(1),
                            (source.height * scale).toInt().coerceAtLeast(1),
                            true
                        )
                    } else source
                    if (prepared !== source) source.recycle()

                    val imageBytes = ByteArrayOutputStream().use { output ->
                        if (!prepared.compress(Bitmap.CompressFormat.JPEG, 86, output)) {
                            throw IllegalStateException("Could not encode the screenshot.")
                        }
                        output.toByteArray()
                    }
                    prepared.recycle()

                    panelResult?.text = "The local vision model is reading the screen…"
                    visionExecutor.execute {
                        try {
                            val answer = model.describeImage(
                                imageBytes,
                                "Please explain what is visible on this Android screen. Identify the app or editor, read important visible text, and describe any error messages or controls relevant to the user. Be concise and do not guess at unreadable text."
                            ).trim().ifBlank { "The model did not return a screen description." }
                            mainHandler.post {
                                visionBusy = false
                                panelResult?.text = answer.take(12000)
                            }
                        } catch (error: Exception) {
                            mainHandler.post {
                                visionBusy = false
                                panelResult?.text = "Local screen analysis failed: ${error.localizedMessage ?: "unknown error"}"
                            }
                        }
                    }
                } catch (error: Exception) {
                    sourceBitmap?.recycle()
                    restorePanelAfterCapture(panelView, savedParams)
                    visionBusy = false
                    panelResult?.text = "Couldn't analyse this screenshot: ${error.localizedMessage ?: "unknown error"}"
                }
            }

            override fun onFailure(errorCode: Int) {
                restorePanelAfterCapture(panelView, savedParams)
                visionBusy = false
                panelResult?.text = "Android couldn't capture this screen (error $errorCode). Check that screen capture is allowed."
            }
        })
    }

    private fun restorePanelAfterCapture(view: LinearLayout?, params: WindowManager.LayoutParams?) {
        if (view != null && params != null && panel === view && view.parent == null) {
            try { windowManager?.addView(view, params) } catch (_: Exception) { }
        }
    }

    fun readVisibleText(): String {
        val appWindow = windows.firstOrNull { it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION }
        val root = appWindow?.root ?: rootInActiveWindow
            ?: return "No accessible screen content. Open the target app and try again."
        val lines = linkedSetOf<String>()
        fun walk(node: AccessibilityNodeInfo?) {
            if (node == null || lines.size >= 250) return
            val value = node.text?.toString()?.trim().orEmpty()
            if (value.isNotEmpty()) lines.add(value)
            val description = node.contentDescription?.toString()?.trim().orEmpty()
            if (description.isNotEmpty()) lines.add(description)
            for (i in 0 until node.childCount) walk(node.getChild(i))
        }
        walk(root)
        return lines.joinToString("\n").ifBlank {
            "No readable text exposed by this app. Godot canvas/editor areas will need the on-device OCR fallback."
        }
    }

    fun clickVisibleText(label: String): Boolean {
        val root = windows.firstOrNull { it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION }?.root
            ?: rootInActiveWindow ?: return false
        val matches = root.findAccessibilityNodeInfosByText(label)
        val target = matches.firstOrNull { it.isClickable } ?: matches.firstOrNull()
        var node = target
        while (node != null) {
            if (node.isClickable) return node.performAction(AccessibilityNodeInfo.ACTION_CLICK)
            node = node.parent
        }
        return false
    }

    private fun rememberFocusedInput() {
        focusedTargetInput?.recycle()
        focusedTargetInput = null
        val appRoot = windows.firstOrNull {
            it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION
        }?.root ?: rootInActiveWindow
        val focused = appRoot?.findFocus(AccessibilityNodeInfo.FOCUS_INPUT)
        if (focused != null) focusedTargetInput = AccessibilityNodeInfo.obtain(focused)
    }

    fun typeIntoFocusedField(value: String): Boolean {
        val root = windows.firstOrNull { it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION }?.root
            ?: rootInActiveWindow
        val retained = focusedTargetInput
        val focused = if (retained != null && retained.refresh()) retained
        else root?.findFocus(AccessibilityNodeInfo.FOCUS_INPUT) ?: return false
        val args = Bundle().apply {
            putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, value)
        }
        val success = focused.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, args)
        if (success) {
            focusedTargetInput?.recycle()
            focusedTargetInput = null
        }
        return success
    }

    fun swipe(startX: Float, startY: Float, endX: Float, endY: Float): Boolean {
        val path = Path().apply {
            moveTo(startX, startY)
            lineTo(endX, endY)
        }
        val gesture = GestureDescription.Builder()
            .addStroke(GestureDescription.StrokeDescription(path, 0, 350))
            .build()
        return dispatchGesture(gesture, null, null)
    }

    override fun onDestroy() {
        panel?.let { windowManager?.removeView(it) }
        bubble?.let { windowManager?.removeView(it) }
        focusedTargetInput?.recycle()
        focusedTargetInput = null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) textRecognizer.close()
        visionExecutor.shutdownNow()
        panel = null
        bubble = null
        panelLayoutParams = null
        if (instance === this) instance = null
        super.onDestroy()
    }

    companion object {
        @Volatile var instance: ZeroTapAccessibilityService? = null
            private set
    }
}
