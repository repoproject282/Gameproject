package com.originalstudio.zerotapai

import android.app.Activity
import android.app.Application
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.widget.TextView
import org.json.JSONObject
import java.io.File
import java.lang.ref.WeakReference
import java.util.concurrent.Executors

/**
 * Records a local, redacted operational trace while the ZeroTap process is alive.
 * It captures visible GPT handoff state and ZeroTap activity, never private model
 * reasoning. No diagnostic data is sent over the network.
 */
class ZeroTapDiagnosticsApplication : Application(), Application.ActivityLifecycleCallbacks {
    private val handler = Handler(Looper.getMainLooper())
    private val writer = Executors.newSingleThreadExecutor()
    private var mainActivity = WeakReference<MainActivity>(null)
    private val lastValues = mutableMapOf<String, String>()
    private val seenActivityEntries = linkedSetOf<String>()

    private val poll = object : Runnable {
        override fun run() {
            captureDiagnostics()
            handler.postDelayed(this, POLL_INTERVAL_MS)
        }
    }

    override fun onCreate() {
        super.onCreate()
        registerActivityLifecycleCallbacks(this)
        enqueue("PROCESS", "ZeroTap diagnostics monitor started. Local-only recording is active.")
        handler.post(poll)
    }

    /** Called by the Diagnostics screen to avoid waiting for the next poll. */
    fun captureNow() {
        if (Looper.myLooper() == Looper.getMainLooper()) {
            captureDiagnostics()
        } else {
            handler.post { captureDiagnostics() }
        }
    }

    private fun enqueue(kind: String, details: String) {
        writer.execute {
            ZeroTapDiagnosticsLog.append(this, kind, details)
        }
    }

    private fun recordWhenChanged(key: String, value: String?) {
        val normalized = value ?: "[not available]"
        if (lastValues[key] == normalized) return
        lastValues[key] = normalized
        enqueue(key, normalized)
    }

    private fun captureDiagnostics() {
        try {
            val service = ZeroTapAccessibilityService.instance
            if (service != null) {
                val stateFields = listOf(
                    "chatGptActive",
                    "chatGptPackageName",
                    "chatGptStartedAt",
                    "chatGptPolls",
                    "chatGptStablePolls",
                    "chatGptAwaitingSubmission",
                    "chatGptSubmissionChecks",
                    "chatGptSendAttempts",
                    "chatGptReplyReading",
                    "chatGptReplyScrollAttempts",
                    "chatGptReplyRepeatedPages",
                    "chatGptReplyRootRetries"
                )
                val state = stateFields.joinToString("\n") { name ->
                    "$name = ${readField(service, name) ?: "[not available]"}"
                }
                recordWhenChanged("GPT_HANDOFF_STATE", state)
                recordWhenChanged("GPT_PROMPT_SENT", readField(service, "chatGptPrompt")?.toString())
                recordWhenChanged("GPT_VISIBLE_REPLY_FRAGMENT", readField(service, "chatGptLastSnapshot")?.toString())

                val pages = readField(service, "chatGptReplyPages") as? List<*>
                if (pages != null) {
                    val visibleReply = pages.mapNotNull { page ->
                        (page as? List<*>)?.joinToString("\n") { it?.toString().orEmpty() }
                    }.joinToString("\n--- captured page ---\n")
                    recordWhenChanged("GPT_CAPTURED_REPLY_PAGES", visibleReply)
                }

                val history = readField(service, "activityHistory") as? Iterable<*>
                history?.forEach { entry ->
                    val line = entry?.toString()?.takeIf { it.isNotBlank() } ?: return@forEach
                    if (seenActivityEntries.add(line)) enqueue("ZEROTAP_ACTIVITY", line)
                }
                while (seenActivityEntries.size > MAX_SEEN_ACTIVITY_ENTRIES) {
                    val iterator = seenActivityEntries.iterator()
                    if (iterator.hasNext()) {
                        iterator.next()
                        iterator.remove()
                    }
                }
                recordWhenChanged(
                    "FOREGROUND_APP",
                    runCatching { service.activeVisualPackage() }.getOrNull()
                )
            } else {
                recordWhenChanged("ACCESSIBILITY_SERVICE", "ZeroTap accessibility service is not connected.")
            }

            val activity = mainActivity.get()
            if (activity != null && !activity.isFinishing) {
                val fields = listOf(
                    "autonomousInProgress",
                    "autonomousTask",
                    "autonomousStep",
                    "autonomousAwaitingSave",
                    "autonomousNeedsGptReview",
                    "autonomousLastSpecialistReply",
                    "autonomousLastSpecialistGuidance",
                    "gptGodotObservedPackage",
                    "gptGodotProtocolRetryRound",
                    "gptGodotDeviceActionRound"
                )
                fields.forEach { name ->
                    recordWhenChanged("MAIN_ACTIVITY_$name", readField(activity, name)?.toString())
                }
                recordWhenChanged("MAIN_ACTIVITY_STATUS", readTextView(activity, "status"))
                recordWhenChanged("MAIN_ACTIVITY_OUTPUT", readTextView(activity, "output"))
            }
        } catch (error: Exception) {
            enqueue(
                "DIAGNOSTICS_CAPTURE_ERROR",
                "${error.javaClass.simpleName}: ${error.localizedMessage ?: "No further error detail"}"
            )
        }
    }

    private fun readField(target: Any, name: String): Any? = try {
        target.javaClass.getDeclaredField(name).apply { isAccessible = true }.get(target)
    } catch (_: Exception) {
        null
    }

    private fun readTextView(target: Any, name: String): String? {
        val view = readField(target, name) as? TextView ?: return null
        return view.text?.toString()
    }

    override fun onActivityCreated(activity: Activity, state: android.os.Bundle?) {
        if (activity is MainActivity) mainActivity = WeakReference(activity)
    }
    override fun onActivityStarted(activity: Activity) = Unit
    override fun onActivityResumed(activity: Activity) {
        if (activity is MainActivity) mainActivity = WeakReference(activity)
    }
    override fun onActivityPaused(activity: Activity) = Unit
    override fun onActivityStopped(activity: Activity) = Unit
    override fun onActivitySaveInstanceState(activity: Activity, outState: android.os.Bundle) = Unit
    override fun onActivityDestroyed(activity: Activity) {
        if (activity is MainActivity && mainActivity.get() === activity) {
            mainActivity.clear()
        }
    }

    companion object {
        private const val POLL_INTERVAL_MS = 850L
        private const val MAX_SEEN_ACTIVITY_ENTRIES = 3000
    }
}

/** Append-only local diagnostics file with bounded size and conservative redaction. */
internal object ZeroTapDiagnosticsLog {
    private const val FILE_NAME = "zerotap-diagnostics.jsonl"
    private const val MAX_FILE_BYTES = 2_000_000L
    private const val RETAIN_BYTES = 1_200_000

    @Synchronized
    fun append(application: Application, kind: String, details: String) {
        try {
            val file = File(application.filesDir, FILE_NAME)
            file.parentFile?.mkdirs()
            if (file.exists() && file.length() > MAX_FILE_BYTES) trim(file)
            val record = JSONObject()
                .put("time", System.currentTimeMillis())
                .put("kind", kind.take(80))
                .put("details", redact(details).take(16000))
            file.appendText(record.toString() + "\n", Charsets.UTF_8)
        } catch (_: Exception) {
            // Diagnostics must never interfere with the user's task.
        }
    }

    @Synchronized
    fun buildReport(application: Application): String {
        val header = buildString {
            append("ZEROTAP DIAGNOSTIC REPORT\n")
            append("App version: ").append(BuildConfig.VERSION_NAME).append(" (").append(BuildConfig.VERSION_CODE).append(")\n")
            append("Device: ").append(Build.MANUFACTURER).append(" ").append(Build.MODEL).append("\n")
            append("Android API: ").append(Build.VERSION.SDK_INT).append("\n")
            append("Generated: ").append(java.text.DateFormat.getDateTimeInstance().format(java.util.Date())).append("\n")
            append("Storage: local app-private file; no diagnostic upload is performed.\n")
            append("This report contains observable instructions/replies and ZeroTap operational state, not private model reasoning.\n")
            append("Sensitive-looking values are redacted automatically.\n")
            append("============================================================\n\n")
        }
        val file = File(application.filesDir, FILE_NAME)
        if (!file.exists()) return header + "No diagnostic events have been recorded yet."
        val body = StringBuilder()
        runCatching {
            file.forEachLine(Charsets.UTF_8) { line ->
                val record = JSONObject(line)
                val time = java.text.DateFormat.getDateTimeInstance().format(
                    java.util.Date(record.optLong("time"))
                )
                body.append("[").append(time).append("] ")
                    .append(record.optString("kind", "EVENT")).append("\n")
                    .append(record.optString("details")).append("\n\n")
            }
        }.onFailure {
            body.append("\n[Some log lines could not be decoded: ")
                .append(it.javaClass.simpleName).append("]\n")
        }
        return header + body.toString().ifBlank { "No diagnostic events have been recorded yet." }
    }

    @Synchronized
    fun clear(application: Application) {
        runCatching { File(application.filesDir, FILE_NAME).delete() }
    }

    internal fun redact(value: String): String {
        var safe = value
        safe = safe.replace(
            Regex("(?i)(authorization\\s*[:=]\\s*bearer\\s+)\\S+"),
            "\\$1[REDACTED]"
        )
        safe = safe.replace(
            Regex("(?i)\\b(api[_ -]?key|password|passcode|pin|otp|verification code|recovery phrase|access token|secret)\\b\\s*[:=]\\s*[^\\s,;]+"),
            "\\$1=[REDACTED]"
        )
        safe = safe.replace(
            Regex("(?i)\\b(?:gsk_|sk-|ghp_|github_pat_|AIza)[A-Za-z0-9_-]{12,}\\b"),
            "[SECRET REDACTED]"
        )
        safe = safe.replace(
            Regex("[A-Z0-9._%+-]+@[A-Z0-9.-]+\\.[A-Z]{2,}", RegexOption.IGNORE_CASE),
            "[EMAIL REDACTED]"
        )
        safe = safe.replace(
            Regex("\\b(?:\\+?\\d[\\d ()-]{7,}\\d)\\b"),
            "[PHONE/NUMBER REDACTED]"
        )
        return safe
    }

    private fun trim(file: File) {
        val bytes = file.readBytes()
        if (bytes.size <= RETAIN_BYTES) return
        val start = bytes.size - RETAIN_BYTES
        var firstLineEnd = start
        while (firstLineEnd < bytes.size && bytes[firstLineEnd] != '\n'.code.toByte()) firstLineEnd++
        val retained = if (firstLineEnd < bytes.size) {
            bytes.copyOfRange(firstLineEnd + 1, bytes.size)
        } else {
            ByteArray(0)
        }
        file.writeBytes(retained)
    }
}
