package com.originalstudio.zerotapai

import android.app.Activity
import android.app.Application
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.widget.TextView
import com.originalstudio.zerotapai.diagnostics.ZeroTapDiagnosticLoggerV2
import org.json.JSONObject
import java.io.File
import java.lang.ref.WeakReference
import java.util.Locale
import java.util.concurrent.Executors

/**
 * Process-local cache of Android's launchable app labels. Package lifecycle
 * broadcasts invalidate it, so initial and recovery prompts do not repeatedly
 * rescan PackageManager for an unchanged device app list.
 */
internal object InstalledAppLaunchCatalog {
    private val lock = Any()
    private var cachedApps: List<InstalledAppLabelCandidate>? = null

    fun get(context: Context): List<InstalledAppLabelCandidate> = synchronized(lock) {
        cachedApps?.let { return@synchronized it }
        val packageManager = context.applicationContext.packageManager
        val apps = try {
            packageManager.getInstalledApplications(0).mapNotNull { app ->
                if (packageManager.getLaunchIntentForPackage(app.packageName) == null) {
                    return@mapNotNull null
                }
                val label = runCatching { packageManager.getApplicationLabel(app).toString() }
                    .getOrDefault("")
                    .replace(Regex("\\s+"), " ")
                    .trim()
                    .take(80)
                if (label.isBlank()) null else InstalledAppLabelCandidate(label, app.packageName)
            }.distinctBy { it.packageName.lowercase(Locale.ROOT) }
                .sortedBy { it.label.lowercase(Locale.ROOT) }
        } catch (_: Exception) {
            return@synchronized emptyList()
        }
        cachedApps = apps
        apps
    }

    fun invalidate() = synchronized(lock) {
        cachedApps = null
    }
}

/**
 * Records a local, redacted operational trace while the ZeroTap process is alive.
 * It captures visible GPT handoff state and ZeroTap activity, never private model
 * reasoning. No diagnostic data is sent over the network.
 */
class ZeroTapDiagnosticsApplication : Application(), Application.ActivityLifecycleCallbacks {
    val diagnosticLoggerV2: ZeroTapDiagnosticLoggerV2 by lazy(LazyThreadSafetyMode.SYNCHRONIZED) {
        ZeroTapDiagnosticLoggerV2(
            context = this,
            appVersion = BuildConfig.VERSION_NAME,
            deviceModel = "${Build.MANUFACTURER} ${Build.MODEL}",
            apiLevel = Build.VERSION.SDK_INT,
            verbosePrompts = false
        )
    }

    private val handler = Handler(Looper.getMainLooper())
    private val writer = Executors.newSingleThreadExecutor()
    private var mainActivity = WeakReference<MainActivity>(null)
    private val lastValues = mutableMapOf<String, String>()
    private var initialObservationStartedAtMs = 0L
    private var initialObservationTimeoutReported = false

    private val packageChangeReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            InstalledAppLaunchCatalog.invalidate()
        }
    }

    private val poll = object : Runnable {
        override fun run() {
            captureDiagnostics()
            handler.postDelayed(this, POLL_INTERVAL_MS)
        }
    }

    @Suppress("DEPRECATION")
    private fun registerPackageChangeReceiver() {
        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_PACKAGE_ADDED)
            addAction(Intent.ACTION_PACKAGE_REMOVED)
            addAction(Intent.ACTION_PACKAGE_REPLACED)
            addAction(Intent.ACTION_PACKAGE_CHANGED)
            addDataScheme("package")
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(packageChangeReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(packageChangeReceiver, filter)
        }
    }

    override fun onCreate() {
        super.onCreate()
        registerPackageChangeReceiver()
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

    /** Persist each already-redacted accessibility activity event immediately. */
    fun recordActivityEvent(details: String) {
        enqueue("ZEROTAP_ACTIVITY", details)
    }

    private fun enqueue(kind: String, details: String) {
        writer.execute {
            // V2 is authoritative for run-oriented telemetry; the legacy JSONL trace
            // remains a fallback so existing diagnostics are never lost on migration.
            runCatching { diagnosticLoggerV2.logLegacy(kind, details) }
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
                recordWhenChanged("ACCESSIBILITY_SERVICE", "Connected")
                val stateFields = listOf(
                    "chatGptActive",
                    "chatGptPackageName",
                    "chatGptStartedAt",
                    "chatGptPolls",
                    "chatGptStablePolls",
                    "chatGptAwaitingSubmission",
                    "chatGptSubmissionChecks",
                    "chatGptSendAttempts",
                    "chatGptSendActionAccepted",
                    "chatGptUserMessageVisible",
                    "chatGptSubmissionVerified",
                    "chatGptReplyReading",
                    "chatGptReplyScrollAttempts",
                    "chatGptReplyRepeatedPages",
                    "chatGptReplyRootRetries"
                )
                val state = stateFields.joinToString("\n") { name ->
                    "$name = ${readField(service, name) ?: "[not available]"}"
                }
                recordWhenChanged("GPT_HANDOFF_STATE", state)
                recordWhenChanged("GPT_SEND_ACTION_ACCEPTED", readField(service, "chatGptSendActionAccepted")?.toString())
                recordWhenChanged("GPT_USER_MESSAGE_VISIBLE", readField(service, "chatGptUserMessageVisible")?.toString())
                recordWhenChanged("GPT_SUBMISSION_CONFIRMED", readField(service, "chatGptSubmissionVerified")?.toString())
                recordWhenChanged("GPT_VISIBLE_REPLY_FRAGMENT", readField(service, "chatGptLastSnapshot")?.toString())

                val pages = readField(service, "chatGptReplyPages") as? List<*>
                if (pages != null) {
                    val visibleReply = pages.mapNotNull { page ->
                        (page as? List<*>)?.joinToString("\n") { it?.toString().orEmpty() }
                    }.joinToString("\n--- captured page ---\n")
                    recordWhenChanged("GPT_CAPTURED_REPLY_PAGES", visibleReply)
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
                val activityStatus = readTextView(activity, "status")
                recordWhenChanged("MAIN_ACTIVITY_STATUS", activityStatus)
                recordWhenChanged("MAIN_ACTIVITY_OUTPUT", readTextView(activity, "output"))
                monitorInitialScreenObservation(activity, service, activityStatus)
            }
        } catch (error: Exception) {
            enqueue(
                "DIAGNOSTICS_CAPTURE_ERROR",
                "${error.javaClass.simpleName}: ${error.localizedMessage ?: "No further error detail"}"
            )
        }
    }

    /**
     * The main screen announces the initial GPT handoff before its screen-observation
     * callback has returned. If that exact stage remains active without a GPT session,
     * stop the run instead of leaving the UI spinning indefinitely.
     */
    private fun monitorInitialScreenObservation(
        activity: Activity,
        service: ZeroTapAccessibilityService?,
        statusText: String?
    ) {
        val isTaskActive = readField(activity, "autonomousInProgress") as? Boolean == true
        val gptActive = service?.let { readField(it, "chatGptActive") as? Boolean } == true
        val isWaitingForInitialObservation =
            isTaskActive &&
            statusText == INITIAL_SCREEN_OBSERVATION_STATUS &&
            !gptActive

        if (!isWaitingForInitialObservation) {
            if (initialObservationStartedAtMs != 0L) {
                val elapsed = System.currentTimeMillis() - initialObservationStartedAtMs
                if (statusText != INITIAL_SCREEN_OBSERVATION_STATUS && elapsed > 0L) {
                    enqueue(
                        "INITIAL_SCREEN_OBSERVATION_STAGE_EXIT",
                        "The initial observation stage ended after ${elapsed}ms. New status: ${statusText ?: "[unavailable]"}. ChatGPT active: $gptActive."
                    )
                }
            }
            initialObservationStartedAtMs = 0L
            initialObservationTimeoutReported = false
            return
        }

        val now = System.currentTimeMillis()
        if (initialObservationStartedAtMs == 0L) {
            initialObservationStartedAtMs = now
            initialObservationTimeoutReported = false
            enqueue(
                "INITIAL_SCREEN_OBSERVATION_STARTED",
                "ZeroTap is waiting for the initial Android screen-observation callback. Accessibility service connected: ${service != null}; ChatGPT session active: $gptActive."
            )
            return
        }

        val elapsed = now - initialObservationStartedAtMs
        if (elapsed < INITIAL_SCREEN_OBSERVATION_TIMEOUT_MS || initialObservationTimeoutReported) return

        initialObservationTimeoutReported = true
        val message =
            "ZeroTap timed out waiting for the initial Android screen observation after ${INITIAL_SCREEN_OBSERVATION_TIMEOUT_MS / 1000L} seconds. The ChatGPT request was not submitted, and no device action was attempted. The stalled run has been stopped; review the diagnostic report for the last observed service and app state."
        enqueue(
            "INITIAL_SCREEN_OBSERVATION_TIMEOUT",
            "Elapsed: ${elapsed}ms; accessibility service connected: ${service != null}; chatGptActive: $gptActive; no GPT prompt submission or device action was observed."
        )

        try {
            val finishMethod = activity.javaClass.getDeclaredMethod(
                "finishGptGodotTask",
                String::class.java,
                Boolean::class.javaPrimitiveType
            )
            finishMethod.isAccessible = true
            finishMethod.invoke(activity, message, false)
            enqueue(
                "INITIAL_SCREEN_OBSERVATION_TIMEOUT_ACTION",
                "Stopped the stalled task through MainActivity's normal cleanup path. Active automation was cancelled and its pending checkpoint was cleared."
            )
        } catch (error: Exception) {
            enqueue(
                "INITIAL_SCREEN_OBSERVATION_TIMEOUT_ACTION",
                "Could not invoke the normal task cleanup method: ${error.javaClass.simpleName}: ${error.localizedMessage ?: "unknown error"}. The timeout was detected, but the user must press Stop running."
            )
            runCatching {
                readField(activity, "status")?.let { (it as? TextView)?.text = "Screen observation timed out" }
                readField(activity, "output")?.let { (it as? TextView)?.text = message + " Press Stop running to cancel this attempt." }
            }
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
        private const val POLL_INTERVAL_MS = 2500L
        private const val INITIAL_SCREEN_OBSERVATION_TIMEOUT_MS = 30000L
        private const val INITIAL_SCREEN_OBSERVATION_STATUS = "Asking ChatGPT • free app handoff"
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
        // Preserve telemetry values before applying PII redaction. Timestamps and
        // counters are operational facts, not phone numbers or credentials.
        val protected = mutableListOf<String>()
        val pattern = Regex("(?im)^((?:chatGpt)?(?:StartedAt|Polls|StablePolls|SubmissionChecks|SendAttempts|ReplyScrollAttempts|ReplyRepeatedPages|ReplyRootRetries|durationMs|chars|pages|attempt|round|check|composerChars|promptChars|lenDelta)\\s*=\\s*)([^\\r\\n]+)")
        var input = pattern.replace(value) { match ->
            val token = "ZXNUM${protected.size}XZ"
            protected.add(match.groupValues[2])
            match.groupValues[1] + token
        }
        var safe = input
        safe = safe.replace(
            Regex("(?i)(authorization\\s*[:=]\\s*bearer\\s+)\\S+"),
            "\$1[REDACTED]"
        )
        safe = safe.replace(
            Regex("(?i)\\b(api[_ -]?key|password|passcode|pin|otp|verification code|recovery phrase|access token|secret)\\b\\s*[:=]\\s*[^\\s,;]+"),
            "\$1=[REDACTED]"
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
        protected.forEachIndexed { index, original -> safe = safe.replace("ZXNUM${index}XZ", original) }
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
