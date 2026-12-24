package com.originalstudio.zerotapai.diagnostics

import android.content.Context
import java.io.File
import java.security.MessageDigest
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.atomic.AtomicInteger

enum class StopOrigin { NONE, USER_CANCELLED, INTERNAL_ABORT, TIMEOUT, SAFETY_GATE }
enum class RunOutcome { RUNNING, TASK_COMPLETE, STOPPED, BLOCKED, ERROR }
enum class LaunchPath { NORMAL_NEW_CHAT, IMAGE_SHARE, FOLLOW_UP_RETRY }
enum class ReplyCaptureQuality {
    NO_REPLY, UI_ONLY, PARTIAL_REPLY, PROMPT_BOUNDARY_MISSING,
    WRONG_CONTRACT_BLOCK, MALFORMED_REPLY, VALID_REPLY
}
enum class ParseRejectCode {
    NONE, EMPTY_EXTRACTED_REPLY, MISSING_OPEN_MARKER, EMPTY_BLOCK_BODY,
    MISSING_END_MARKER, TRAILING_TEXT_AFTER_END, INVALID_JSON,
    UNKNOWN_CONTROL_ID, WRONG_CONTRACT
}

data class RunSummary(
    val runId: String,
    val startTimeMs: Long,
    var endTimeMs: Long? = null,
    val mode: String,
    val launchPath: LaunchPath,
    var foregroundPkg: String,
    var outcome: RunOutcome = RunOutcome.RUNNING,
    var stopOrigin: StopOrigin = StopOrigin.NONE,
    var captureQuality: ReplyCaptureQuality = ReplyCaptureQuality.NO_REPLY,
    var lastRejectCode: ParseRejectCode = ParseRejectCode.NONE,
    var finalBlocker: String = ""
)

class ZeroTapDiagnosticLoggerV2(
    context: Context,
    private val appVersion: String,
    private val deviceModel: String,
    private val apiLevel: Int,
    private val verbosePrompts: Boolean = false
) {
    private val logFile = File(context.filesDir, "zerotap_diag_v2.log")
    private val timeFmt = SimpleDateFormat("HH:mm:ss.SSS", Locale.US)
    private val runCounter = AtomicInteger(0)
    private val runs = mutableListOf<RunSummary>()
    private val loggedPromptUuids = mutableSetOf<String>()
    @Volatile private var currentRunId: String = "SYS"
    private val lock = Any()

    private val emailRegex = Regex("[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}")
    private val tokenRegex = Regex("(sk-[A-Za-z0-9_-]{12,}|Bearer\\s+[A-Za-z0-9._-]+)")
    private val phoneRegex = Regex("(?<!\\d)(?:\\+?\\d[\\s-]?){9,14}\\d(?!\\d)")

    fun startRun(
        taskPreview: String,
        routeMode: String,
        needsFolder: Boolean,
        attachedFolder: String?,
        launchPath: LaunchPath,
        foregroundPkg: String
    ): String = synchronized(lock) {
        val id = "R${runCounter.incrementAndGet()}"
        currentRunId = id
        runs.add(RunSummary(
            runId = id,
            startTimeMs = System.currentTimeMillis(),
            mode = routeMode,
            launchPath = launchPath,
            foregroundPkg = foregroundPkg
        ))
        append(
            event = "RUN_START",
            "task" to redactUntrusted(taskPreview).trim().take(120),
            "route" to routeMode,
            "needsFolder" to needsFolder,
            "attached" to redactUntrusted(attachedFolder ?: "none").take(80),
            "launchPath" to launchPath.name,
            "fg" to foregroundPkg
        )
        id
    }

    fun endRun(outcome: RunOutcome, stopOrigin: StopOrigin, blocker: String = "") = synchronized(lock) {
        if (currentRunId == "SYS") return@synchronized
        val now = System.currentTimeMillis()
        val summary = runs.lastOrNull { it.runId == currentRunId && it.endTimeMs == null }
        val durationMs = summary?.let {
            it.endTimeMs = now
            it.outcome = outcome
            it.stopOrigin = stopOrigin
            if (blocker.isNotBlank()) it.finalBlocker = redactUntrusted(blocker).take(300)
            now - it.startTimeMs
        } ?: -1L
        append(
            event = "RUN_END",
            "outcome" to outcome.name,
            "stopOrigin" to stopOrigin.name,
            "durationMs" to durationMs,
            "blocker" to redactUntrusted(blocker).take(300)
        )
        currentRunId = "SYS"
    }

    fun logPromptPrepared(
        uuid: String,
        fullPrompt: String,
        allowedContracts: List<String>,
        saveExportAllowed: Boolean,
        intentAction: String?,
        extraText: String?
    ) = synchronized(lock) {
        val firstSeen = loggedPromptUuids.add(uuid)
        append(
            event = "PROMPT_PREP",
            "uuid" to uuid.take(8),
            "repeat" to !firstSeen,
            "chars" to fullPrompt.length,
            "sha8" to sha256Prefix(fullPrompt),
            "contracts" to allowedContracts.joinToString(","),
            "saveExportAllowed" to saveExportAllowed,
            "intentAction" to (intentAction ?: "none"),
            "extraTextSet" to (extraText != null),
            "extraTextChars" to (extraText?.length ?: 0)
        )
        if (verbosePrompts && firstSeen) {
            appendRaw("PROMPT_BODY_DISABLED_BY_DEFAULT uuid=${uuid.take(8)} chars=${fullPrompt.length}")
        }
    }

    fun logComposerCheck(
        checkNumber: Int,
        launchPath: LaunchPath,
        welcomeCards: Int,
        editable: Boolean,
        composerText: String,
        expectedPromptUuid: String?,
        expectedPromptLength: Int?,
        verdict: String,
        reason: String
    ) = synchronized(lock) {
        val trimmed = composerText.trimStart()
        val startsWithMarker = trimmed.startsWith("[[ZERO_TAP_PROMPT_START:")
        val foundUuid = if (startsWithMarker) {
            Regex("\\[\\[ZERO_TAP_PROMPT_START:([0-9a-fA-F-]+)\\]\\]")
                .find(trimmed)?.groupValues?.getOrNull(1)
        } else null
        val uuidMatch = expectedPromptUuid != null && foundUuid == expectedPromptUuid
        val lengthDelta = expectedPromptLength?.let { composerText.length - it }
        append(
            event = "COMPOSER_CHECK",
            "check" to checkNumber,
            "launchPath" to launchPath.name,
            "welcomeCards" to welcomeCards,
            "editable" to editable,
            "composerChars" to composerText.length,
            "promptChars" to (expectedPromptLength ?: -1),
            "lenDelta" to (lengthDelta ?: -1),
            "startsWithMarker" to startsWithMarker,
            "foundUuid" to (foundUuid?.take(8) ?: "none"),
            "uuidMatch" to uuidMatch,
            "verdict" to verdict,
            "reason" to redactUntrusted(reason).take(180)
        )
    }

    fun logReplyCapture(
        attempt: Int,
        retryRound: Int,
        expectedUuid: String,
        foundUuid: String?,
        expandAttempted: Boolean,
        expandVerified: Boolean,
        boundaryVisible: Boolean,
        pages: Int,
        rawChars: Int,
        scopedChars: Int,
        strippedChromeLines: Int,
        footerFound: Boolean,
        quality: ReplyCaptureQuality
    ) = synchronized(lock) {
        runs.lastOrNull { it.runId == currentRunId }?.captureQuality = quality
        append(
            event = "REPLY_CAPTURE",
            "attempt" to attempt,
            "round" to retryRound,
            "expectedUuid" to expectedUuid.take(8),
            "foundUuid" to (foundUuid?.take(8) ?: "none"),
            "expandAttempted" to expandAttempted,
            "expandVerified" to expandVerified,
            "boundaryVisible" to boundaryVisible,
            "pages" to pages,
            "rawChars" to rawChars,
            "scopedChars" to scopedChars,
            "strippedChrome" to strippedChromeLines,
            "footerFound" to footerFound,
            "quality" to quality.name
        )
    }

    fun logParseResult(
        expectedContracts: List<String>,
        foundBlockType: String?,
        valid: Boolean,
        rejectCode: ParseRejectCode,
        extractedSnippet: String
    ) = synchronized(lock) {
        runs.lastOrNull { it.runId == currentRunId }?.lastRejectCode = rejectCode
        append(
            event = "PARSE_RESULT",
            "expected" to expectedContracts.joinToString(","),
            "found" to (foundBlockType ?: "none"),
            "valid" to valid,
            "rejectCode" to rejectCode.name,
            "snippet" to redactUntrusted(extractedSnippet).take(300)
        )
    }

    fun logRetryTrigger(
        retryRound: Int,
        reason: String,
        previousQuality: ReplyCaptureQuality,
        previousContracts: List<String>,
        nextContracts: List<String>
    ) = synchronized(lock) {
        val dropped = previousContracts - nextContracts.toSet()
        append(
            event = "RETRY_TRIGGER",
            "round" to retryRound,
            "reason" to redactUntrusted(reason).take(180),
            "previousQuality" to previousQuality.name,
            "previousContracts" to previousContracts.joinToString(","),
            "nextContracts" to nextContracts.joinToString(","),
            "dropped" to if (dropped.isEmpty()) "none" else dropped.joinToString(",")
        )
    }

    fun logLegacy(tag: String, message: String) = synchronized(lock) {
        append(event = tag, "msg" to redactTelemetrySafe(message).take(400))
    }

    fun currentCaptureQuality(): ReplyCaptureQuality = synchronized(lock) {
        runs.lastOrNull { it.runId == currentRunId }?.captureQuality ?: ReplyCaptureQuality.NO_REPLY
    }

    fun clear() = synchronized(lock) {
        logFile.delete()
        runs.clear()
        loggedPromptUuids.clear()
        currentRunId = "SYS"
    }

    fun exportReport(): String = synchronized(lock) {
        val sb = StringBuilder()
        sb.appendLine("ZEROTAP DIAGNOSTIC REPORT v2")
        sb.appendLine("App: $appVersion | Device: $deviceModel | API: $apiLevel | Local-only")
        sb.appendLine("Generated: ${SimpleDateFormat("dd MMM yyyy HH:mm:ss", Locale.US).format(Date())}")
        sb.appendLine("=".repeat(72))
        sb.appendLine("RUN SUMMARY (${runs.size} runs)")
        runs.forEach { r ->
            val duration = r.endTimeMs?.let { "${(it - r.startTimeMs) / 1000.0}s" } ?: "running"
            sb.appendLine("${r.runId} | ${r.mode} | ${r.launchPath} | ${r.outcome} | ${r.stopOrigin} | ${duration} | ${r.foregroundPkg}")
            if (r.captureQuality != ReplyCaptureQuality.NO_REPLY) sb.appendLine("  capture=${r.captureQuality}")
            if (r.lastRejectCode != ParseRejectCode.NONE) sb.appendLine("  reject=${r.lastRejectCode}")
            if (r.finalBlocker.isNotBlank()) sb.appendLine("  blocker=${r.finalBlocker}")
        }
        sb.appendLine("=".repeat(72))
        sb.appendLine("EVENT LOG")
        if (logFile.exists()) sb.append(logFile.readText(Charsets.UTF_8))
        else sb.appendLine("No V2 events recorded.")
        sb.toString()
    }

    private fun append(event: String, vararg fields: Pair<String, Any?>) {
        val file = logFile
        try {
            file.parentFile?.mkdirs()
            val timestamp = timeFmt.format(Date())
            val payload = fields.joinToString(" | ") { (key, value) ->
                "$key=${value?.toString()?.replace("\\n", " ") ?: "none"}"
            }
            file.appendText("[$timestamp] $event $payload\\n", Charsets.UTF_8)
        } catch (_: Exception) {
            // Diagnostics must never interrupt automation.
        }
    }

    private fun appendRaw(value: String) {
        runCatching { logFile.appendText(value.take(2000) + "\\n", Charsets.UTF_8) }
    }

    private fun sha256Prefix(value: String): String {
        val digest = MessageDigest.getInstance("SHA-256").digest(value.toByteArray(Charsets.UTF_8))
        return digest.take(4).joinToString("") { "%02x".format(it) }
    }

    private fun redactTelemetrySafe(value: String): String {
        val protected = mutableListOf<String>()
        val pattern = Regex("(?im)^((?:chatGpt)?(?:StartedAt|Timestamp|TimeMs|Polls|StablePolls|SubmissionChecks|SendAttempts|ReplyScrollAttempts|ReplyRepeatedPages|ReplyRootRetries|durationMs|chars|pages|attempt|round|check|composerChars|promptChars|lenDelta)\\s*=\\s*)([^\\r\\n]+)")
        var safe = pattern.replace(value) { match ->
            val token = "ZXNUM${protected.size}XZ"
            protected.add(match.groupValues[2])
            match.groupValues[1] + token
        }
        safe = redactUntrusted(safe)
        protected.forEachIndexed { index, original -> safe = safe.replace("ZXNUM${index}XZ", original) }
        return safe
    }

    private fun redactUntrusted(value: String): String {
        var safe = value
        safe = emailRegex.replace(safe, "[EMAIL REDACTED]")
        safe = tokenRegex.replace(safe, "[TOKEN REDACTED]")
        safe = phoneRegex.replace(safe, "[PHONE REDACTED]")
        return safe
    }
}
