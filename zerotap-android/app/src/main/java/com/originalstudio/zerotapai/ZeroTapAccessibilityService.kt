package com.originalstudio.zerotapai

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.GestureDescription
import android.content.ClipboardManager
import android.content.Intent
import android.net.Uri
import androidx.core.content.FileProvider
import android.graphics.Path
import android.graphics.Rect
import android.graphics.Bitmap
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.view.Display
import android.view.View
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
import android.widget.ScrollView
import android.widget.TextView
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.UUID
import org.json.JSONObject
import org.json.JSONTokener
import com.originalstudio.zerotapai.diagnostics.LaunchPath
import com.originalstudio.zerotapai.diagnostics.ParseRejectCode
import com.originalstudio.zerotapai.diagnostics.ReplyCaptureQuality
import com.originalstudio.zerotapai.diagnostics.ZeroTapDiagnosticLoggerV2
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

internal fun isSensitiveZeroTapTextEntry(isPassword: Boolean, fieldDescription: String): Boolean {
    if (isPassword) return true
    val sensitivePatterns = listOf(
        Regex("""\b(password|passcode|pass phrase|pin)\b""", RegexOption.IGNORE_CASE),
        Regex("""\b(one[ -]?time (code|password)|otp|verification code|authentication code)\b""", RegexOption.IGNORE_CASE),
        Regex("""\b(authenticator|recovery (phrase|code)|security question|secret)\b""", RegexOption.IGNORE_CASE)
    )
    return sensitivePatterns.any { it.containsMatchIn(fieldDescription) } ||
        ZeroTapSafetyPolicy.isRestrictedField(fieldDescription)
}

internal data class BlenderScreenshotOcrLine(
    val text: String,
    val centerX: Int,
    val centerY: Int
)

internal data class BlenderScreenshotOcrSnapshot(
    val lines: List<BlenderScreenshotOcrLine>,
    val status: String
)

/** Blender always gets an ML Kit OCR pass, including when local vision is loaded. */
internal fun shouldRunBlenderScreenshotOcr(
    observedBlenderScreen: Boolean,
    hasLocalVisionModel: Boolean
): Boolean = observedBlenderScreen || !hasLocalVisionModel

/** Convert one ML Kit line's bounding-box centre into screenshot-relative 0..1000 coordinates. */
internal fun normaliseBlenderScreenshotOcrLine(
    text: String,
    bounds: android.graphics.Rect?,
    imageWidth: Int,
    imageHeight: Int
): BlenderScreenshotOcrLine? {
    val cleanText = text.replace(Regex("\\s+"), " ").trim()
    if (cleanText.isBlank() || bounds == null || imageWidth <= 0 || imageHeight <= 0) return null
    val centerX = (bounds.exactCenterX() * 1000.0 / imageWidth).toInt().coerceIn(0, 1000)
    val centerY = (bounds.exactCenterY() * 1000.0 / imageHeight).toInt().coerceIn(0, 1000)
    return BlenderScreenshotOcrLine(cleanText, centerX, centerY)
}

internal data class ChatGptReplyMerge(
    val text: String,
    val promptBoundaryFound: Boolean
)

internal data class ChatGptPromptBoundary(
    val prompt: String,
    val anchor: String,
    val startAnchor: String
)

internal fun selectForegroundApplicationPackage(
    activeApplicationPackage: String?,
    fallbackApplicationPackage: String?
): String? =
    activeApplicationPackage?.takeIf { it.isNotBlank() }
        ?: fallbackApplicationPackage?.takeIf { it.isNotBlank() }

internal fun formatVisibleControlSnapshotRow(
    index: Int,
    label: String,
    left: Int,
    top: Int,
    right: Int,
    bottom: Int,
    clickable: Boolean,
    scrollable: Boolean,
    editable: Boolean,
    focused: Boolean,
    enabled: Boolean
): String =
    "$index. $label bounds=$left,$top,$right,$bottom " +
        "click=$clickable scroll=$scrollable edit=$editable focused=$focused enabled=$enabled"

internal const val SCREEN_CAPTURE_BLOCK_PAYMENT = -2
internal const val SCREEN_CAPTURE_BLOCK_UNVERIFIED = -4
internal const val CHATGPT_COLLAPSED_PROMPT_TIMEOUT_MS = 15000L
internal const val CHATGPT_NEW_CHAT_VERIFY_MAX_ATTEMPTS = 24
internal const val CHATGPT_ACCESSIBILITY_EVENT_POLL_DELAY_MS = 350L
internal const val CHATGPT_NEW_CHAT_VERIFY_RETRY_DELAY_MS = 450L
internal const val CHATGPT_REPLY_POLL_DELAY_MS = 450L
internal const val CHATGPT_ROOT_RETRY_DELAY_MS = 650L

/** Prefer the active ChatGPT app window over an inactive split-screen or stale app window. */
internal fun chatGptWindowPriority(isActive: Boolean, isFocused: Boolean): Int =
    (if (isActive) 2 else 0) + (if (isFocused) 1 else 0)

internal fun shouldRetryChatGptNewChatVerification(attempt: Int): Boolean =
    attempt + 1 < CHATGPT_NEW_CHAT_VERIFY_MAX_ATTEMPTS

internal const val CHATGPT_REPLY_POSITIONING_STABLE_PAGE_LIMIT = 2
internal const val CHATGPT_REPLY_PAGE_REPEAT_LIMIT = 2
internal const val CHATGPT_REPLY_POSITIONING_POLL_DELAY_MS = 600L
internal const val CHATGPT_REPLY_PAGE_POLL_DELAY_MS = 600L

internal fun shouldContinueChatGptReplyPositioning(
    previousPage: List<String>?,
    currentPage: List<String>,
    repeatedPageCount: Int,
    attempts: Int
): Boolean =
    attempts < MAX_CHATGPT_REPLY_SCROLL_PAGES &&
        (previousPage == null || previousPage != currentPage ||
            repeatedPageCount < CHATGPT_REPLY_POSITIONING_STABLE_PAGE_LIMIT)

internal fun shouldContinueChatGptReplyPageCollection(
    promptVisible: Boolean,
    repeatedPageCount: Int,
    scrollAttempts: Int
): Boolean =
    !promptVisible &&
        repeatedPageCount < CHATGPT_REPLY_PAGE_REPEAT_LIMIT &&
        scrollAttempts < MAX_CHATGPT_REPLY_SCROLL_PAGES


/** Keep screenshot OCR bounded: one first-pass check and two spaced retries. */
internal fun shouldCaptureChatGptWelcomeOcr(attempt: Int): Boolean =
    attempt == 0 || attempt == 6 || attempt == 12

internal fun countChatGptWelcomeSuggestionEvidence(visibleLines: Collection<String>): Int {
    val knownSuggestions = setOf(
        "create an image", "create an image or sticker", "summarize text", "help me write", "write or edit", "make a plan",
        "brainstorm", "learn something new", "code", "explore ideas",
        "get advice", "analyze data", "analyse data", "study and learn",
        "write anything", "research"
    )
    val normalisedLines = visibleLines.map {
        it.lowercase().replace(Regex("[^a-z0-9]+"), " ").trim()
    }.toSet()
    return knownSuggestions.count { it in normalisedLines }
}

internal fun hasChatGptWelcomeSuggestionEvidence(visibleLines: Collection<String>): Boolean =
    countChatGptWelcomeSuggestionEvidence(visibleLines) >= 2

internal fun hasChatGptComposerIdentity(identity: String?): Boolean {
    val normalised = identity.orEmpty().lowercase()
    return listOf("message", "ask anything", "chatgpt", "prompt").any(normalised::contains)
}


internal fun buildChatGptWelcomeOcrEvidenceSummary(
    attempt: Int, accessibilityLineCount: Int, ocrLineCount: Int, welcomeSuggestionCount: Int,
    composerAvailable: Boolean, composerEmpty: Boolean, composerLabelRecognised: Boolean,
    newChatSelected: Boolean, captureErrorCode: Int?, captureDetails: String
): String = "check=" + (attempt + 1) + "; accessibilityLines=" + accessibilityLineCount.coerceAtLeast(0) +
    "; ocrLines=" + ocrLineCount.coerceAtLeast(0) + "; welcomeCards=" + welcomeSuggestionCount.coerceAtLeast(0) +
    "; composerAvailable=" + composerAvailable + "; composerEmpty=" + composerEmpty +
    "; composerLabelRecognised=" + composerLabelRecognised + "; newChatSelected=" + newChatSelected +
    "; captureError=" + (captureErrorCode ?: "none") + "; " + captureDetails

internal fun classifyForegroundScreenBlock(
    hasVerifiableRoot: Boolean,
    restricted: Boolean
): Int? = when {
    !hasVerifiableRoot -> SCREEN_CAPTURE_BLOCK_UNVERIFIED
    restricted -> SCREEN_CAPTURE_BLOCK_PAYMENT
    else -> null
}

internal fun shouldUseAccessibilityFastPath(
    preferred: Boolean,
    visualWorkspace: Boolean,
    hasUsefulText: Boolean,
    hasUsefulControls: Boolean,
    hasLocalVisionModel: Boolean = false
): Boolean = preferred && !visualWorkspace && !hasLocalVisionModel &&
    (hasUsefulText || hasUsefulControls)

internal fun shouldFailCollapsedPromptCapture(
    promptStartVisible: Boolean,
    promptEndVisible: Boolean,
    elapsedMillis: Long,
    isGenerating: Boolean = false,
    awaitingSubmission: Boolean = false
): Boolean = promptStartVisible && !promptEndVisible &&
    !isGenerating && !awaitingSubmission &&
    elapsedMillis >= CHATGPT_COLLAPSED_PROMPT_TIMEOUT_MS

/**
 * Appends a per-handoff sentinel after the complete user prompt. The reader must
 * start after this end marker, not after the first 40 characters: long prompts
 * contain example DEVICE_ACTION blocks that must never be mistaken for replies.
 */
internal fun buildChatGptPromptBoundary(prompt: String, token: String): ChatGptPromptBoundary {
    val safeToken = token.filter { it.isLetterOrDigit() || it == '-' || it == '_' }
    require(safeToken.isNotBlank()) { "A non-empty handoff token is required." }
    val startAnchor = "[[ZERO_TAP_PROMPT_START:$safeToken]]"
    val anchor = "[[ZERO_TAP_REPLY_BOUNDARY:$safeToken]]"
    val prefix = "$startAnchor\n"
    val suffix = "\n\nThe final line is a technical reply-capture boundary; do not repeat it in your reply.\n$anchor"
    val bodyLength = (20000 - prefix.length - suffix.length).coerceAtLeast(0)
    return ChatGptPromptBoundary(
        prompt = prefix + prompt.take(bodyLength).trimEnd() + suffix,
        anchor = anchor,
        startAnchor = startAnchor
    )
}

internal fun formatAppScreenContext(
    appLabel: String?,
    packageName: String?,
    windowTitle: String?,
    windowType: String?,
    rootClassName: String?,
    isActive: Boolean,
    isFocused: Boolean
): String {
    fun clean(value: String?): String =
        value.orEmpty().replace('\n', ' ').replace('\r', ' ').replace(Regex("\\s+"), " ").trim()

    val resolvedPackage = clean(packageName).ifBlank { "unavailable" }
    val resolvedLabel = clean(appLabel).ifBlank { resolvedPackage }
    return buildString {
        append("CURRENT ANDROID APP CONTEXT\n")
        append("App: ").append(resolvedLabel).append('\n')
        append("Package: ").append(resolvedPackage).append('\n')
        append("Active window: ").append(clean(windowTitle).ifBlank { "untitled" }).append('\n')
        append("Window type: ").append(clean(windowType).ifBlank { "unknown" }).append('\n')
        append("Root view: ").append(clean(rootClassName).ifBlank { "unknown" }).append('\n')
        append("Window state: active=").append(isActive).append(", focused=").append(isFocused)
    }
}

/** Prefixes successful observations without altering fail-closed safety errors. */
internal fun includeAppScreenContext(context: String, observation: String): String {
    if (observation.startsWith("SCREEN_OBSERVATION_ERROR:")) return observation
    if (context.isBlank()) return observation
    return context + "\n\nFRESH SCREEN OBSERVATION\n" + observation
}


/**
 * Accessibility exposes only the current ChatGPT viewport on some app versions.
 * Pages are supplied in bottom-to-top order; use the new user prompt as a hard
 * boundary so older conversation history is never mistaken for the new answer.
 */
private fun textAfterNonWhitespaceCharacters(value: String, characterCount: Int): String {
    if (characterCount <= 0) return value.trim()
    var consumed = 0
    var index = 0
    while (index < value.length && consumed < characterCount) {
        if (!value[index].isWhitespace()) consumed++
        index++
    }
    return value.substring(index).trim()
}

private fun normaliseChatGptAnchor(value: String): String =
    value.filterNot { it.isWhitespace() }.lowercase()

internal fun chatGptBlankConversationBlockReason(
    visibleLines: Collection<String>,
    composerText: String?,
    composerIdentity: String?,
    composerAvailable: Boolean,
    allowImageAttachmentMetadata: Boolean = false,
    allowExplicitNewChatTitle: Boolean = false,
    allowVerifiedWelcomeSuggestions: Boolean = false
): String {
    if (!composerAvailable) return "ChatGPT did not expose an enabled, visible editable composer."
    if (!composerText.isNullOrBlank()) return "The composer is not empty (${composerText.length} characters); no prompt was sent."

    fun normalise(value: String?): String =
        value.orEmpty().lowercase().replace(Regex("[^a-z0-9]+"), " ").trim()
    val identity = normalise(composerIdentity)
    if (identity.contains("search") || identity.contains("rename")) {
        return "The editable field looks like search or rename, not the message composer."
    }

    val lines = visibleLines.map(::normalise).filter { it.isNotBlank() }
    val welcomePhrases = listOf(
        "what can i help with", "how can i help", "ask anything",
        "message chatgpt", "where should we begin", "what are you working on",
        "start a new chat", "what s on your mind", "what is on your mind",
        "what would you like to do", "start a conversation"
    )
    val knownChrome = setOf(
        "chatgpt", "ask chatgpt", "new chat", "new conversation", "search", "explore gpts",
        "gpts", "library", "settings", "upgrade plan", "temporary chat",
        "attach files", "add photos and files", "voice", "start voice",
        "more", "close sidebar", "open sidebar", "menu"
    )
    val knownSuggestions = setOf(
        "create an image", "summarize text", "help me write", "write or edit", "make a plan",
        "brainstorm", "learn something new", "code", "explore ideas",
        "get advice", "analyze data", "analyse data", "study and learn",
        "write anything", "research"
    )
    val knownImageMetadata = setOf(
        "image", "images", "photo", "photos", "picture", "pictures",
        "image preview", "photo preview", "remove image", "remove photo",
        "1 image", "1 photo", "attached image", "attached photo"
    )
    val hasExplicitNewChatTitle = allowExplicitNewChatTitle &&
        lines.any { it == "new chat" || it == "new conversation" }
    val hasOcrVerifiedWelcomeSuggestions = allowVerifiedWelcomeSuggestions &&
        hasChatGptWelcomeSuggestionEvidence(visibleLines)
    // Handoff smoke-test path: a fresh ChatGPT-window OCR frame with two distinct
    // welcome cards, plus an enabled empty non-search composer, is sufficient.
    // Ignore unrelated accessibility/OCR chrome strings that were blocking the
    // user's prompt from reaching GPT. Drafts, search/rename fields, and payment
    // screens are still rejected by the checks above and the independent safety gate.
    if (hasOcrVerifiedWelcomeSuggestions) return ""
    val hasWelcomeSuggestions = (allowExplicitNewChatTitle &&
        lines.count { it in knownSuggestions } >= 2) || hasOcrVerifiedWelcomeSuggestions
    // The caller found this enabled, visible, editable, empty node inside
    // chatGptRoot(), so the ChatGPT package is already established. Accessibility
    // labels are optional; new-chat welcome/title and no-old-message evidence below
    // are still required, and search/rename fields were rejected above.
    val hasWelcome = lines.any { line -> welcomePhrases.any(line::contains) } ||
        hasWelcomeSuggestions ||
        (allowImageAttachmentMetadata && lines.any { it in setOf("new chat", "new conversation") }) ||
        hasExplicitNewChatTitle
    if (!hasWelcome) {
        return "No recognised new-chat welcome or title was exposed by ChatGPT."
    }

    // Explicit New chat selection or two distinct OCR-verified welcome cards can
    // establish the current home screen. Any unexplained visible text still blocks.
    val unrecognisedCount = lines.count { line ->
        line !in knownChrome && line !in knownSuggestions &&
            !welcomePhrases.any(line::contains) &&
            !Regex("^(good morning|good afternoon|good evening|hello|hi)(?: .*)?$").matches(line) &&
            !(allowImageAttachmentMetadata && line in knownImageMetadata)
    }
    if (unrecognisedCount > 0) {
        return "ChatGPT still exposes $unrecognisedCount unrecognised text item(s); this could be existing conversation content."
    }
    return ""
}

internal fun isVerifiedBlankChatGptConversation(
    visibleLines: Collection<String>,
    composerText: String?,
    composerIdentity: String?,
    composerAvailable: Boolean,
    allowImageAttachmentMetadata: Boolean = false,
    allowExplicitNewChatTitle: Boolean = false,
    allowVerifiedWelcomeSuggestions: Boolean = false
): Boolean = chatGptBlankConversationBlockReason(
    visibleLines = visibleLines,
    composerText = composerText,
    composerIdentity = composerIdentity,
    composerAvailable = composerAvailable,
    allowImageAttachmentMetadata = allowImageAttachmentMetadata,
    allowExplicitNewChatTitle = allowExplicitNewChatTitle,
    allowVerifiedWelcomeSuggestions = allowVerifiedWelcomeSuggestions
).isBlank()

internal fun isChatGptNewConversationControl(
    text: String?,
    contentDescription: String?,
    resourceId: String?
): Boolean {
    fun normalise(value: String?): String =
        value.orEmpty().lowercase().replace(Regex("[^a-z0-9]+"), " ").trim()
    return listOf(text, contentDescription, resourceId).any { raw ->
        val value = normalise(raw)
        value == "new chat" || value == "new chat button" || value.endsWith(" new chat") || value.endsWith(" new chat button") ||
            value == "new conversation" || value == "new conversation button" || value.endsWith(" new conversation") || value.endsWith(" new conversation button")
    }
}

internal fun isChatGptExpandPromptControl(
    text: String?,
    contentDescription: String?,
    resourceId: String?
): Boolean {
    fun normalise(value: String?): String =
        value.orEmpty().lowercase().replace(Regex("[^a-z0-9]+"), " ").trim()
    return listOf(text, contentDescription, resourceId).any { raw ->
        val value = normalise(raw)
        value == "show more" || value.startsWith("show more ") || value.endsWith(" show more") ||
            value == "expand message"
    }
}

internal fun shouldExpandChatGptPrompt(
    promptStartVisible: Boolean,
    promptEndVisible: Boolean,
    expandControlVisible: Boolean,
    expansionAttempts: Int
): Boolean = promptStartVisible && !promptEndVisible && expandControlVisible && expansionAttempts < 2

/** A send gesture is not proof: the unique task marker must be visible outside the composer. */
internal fun chatGptSubmissionConfirmed(
    composerFound: Boolean,
    composerText: String,
    generating: Boolean,
    userMessageVisible: Boolean
): Boolean = userMessageVisible &&
    ((composerFound && composerText.isBlank()) || (!composerFound && generating))

/**
 * A short visible assistant fragment can be the first viewport of a longer
 * completed response. Admit it to the full scroll capture once it is stable;
 * parsing still requires the complete, validated action block.
 */
/**
 * True only when the visible assistant response begins with one complete
 * supported JSON object. A recognized ChatGPT response-footer suffix is
 * permitted; prose, markdown fences, partial JSON and unsupported actions are
 * rejected. The full MainActivity parser remains the final execution gate.
 */
internal fun hasCompleteSupportedChatGptJsonObject(response: String): Boolean {
    val candidate = response.trim()
    if (!candidate.startsWith("{")) return false

    var depth = 0
    var inString = false
    var escaped = false
    var objectEnd = -1
    for (index in candidate.indices) {
        val char = candidate[index]
        if (inString) {
            if (escaped) {
                escaped = false
            } else {
                when (char) {
                    '\\' -> escaped = true
                    '"' -> inString = false
                    in '\u0000'..'\u001f' -> return false
                }
            }
        } else {
            when (char) {
                '"' -> inString = true
                '{' -> depth++
                '}' -> {
                    depth--
                    if (depth < 0) return false
                    if (depth == 0) {
                        objectEnd = index + 1
                        break
                    }
                }
                in '\u0000'..'\u001f' -> if (char != '\n' && char != '\r' && char != '\t') return false
            }
        }
    }
    if (objectEnd <= 0 || inString || escaped || depth != 0) return false

    val suffix = candidate.substring(objectEnd).trim()
    if (suffix.isNotEmpty()) {
        val labels = suffix.lineSequence()
            .map { it.lowercase().replace(Regex("[^a-z0-9]+"), " ").trim() }
            .filter { it.isNotBlank() }
            .toList()
        val allowedFooter = setOf("good response", "bad response", "read aloud", "share", "more actions")
        if (labels.firstOrNull() != "copy" ||
            labels.drop(1).count { it in allowedFooter } < 2
        ) return false
    }

    val jsonText = candidate.substring(0, objectEnd)
    val json = try {
        val tokener = JSONTokener(jsonText)
        val value = tokener.nextValue() as? JSONObject ?: return false
        if (tokener.nextClean() != 0.toChar()) return false
        value
    } catch (_: Exception) {
        return false
    }

    val keys = mutableSetOf<String>()
    val iterator = json.keys()
    while (iterator.hasNext()) keys.add(iterator.next())
    val type = json.opt("type") as? String ?: return false
    fun hasText(key: String, maxLength: Int = Int.MAX_VALUE): Boolean =
        (json.opt(key) as? String)?.let { it.isNotBlank() && it.length <= maxLength } == true
    fun isPositiveInteger(value: Any?): Boolean =
        value is Number && value.toDouble().isFinite() &&
            value.toDouble() >= 1.0 && value.toDouble() % 1.0 == 0.0
    fun hasNumber(key: String): Boolean =
        (json.opt(key) as? Number)?.toDouble()?.isFinite() == true

    return when (type) {
        "report" -> keys == setOf("type", "text") && hasText("text")
        "tap_control" -> when (keys) {
            setOf("type", "control_id") -> isPositiveInteger(json.opt("control_id"))
            setOf("type", "label") -> hasText("label")
            else -> false
        }
        "tap_and_type" -> {
            val allowedKeys = setOf("type", "control_id", "text")
            val withSubmit = allowedKeys + "submit"
            (keys == allowedKeys || keys == withSubmit) &&
                isPositiveInteger(json.opt("control_id")) &&
                hasText("text", 2000) &&
                (!json.has("submit") || json.opt("submit") is Boolean)
        }
        "tap_at" -> keys == setOf("type", "x", "y", "coordinate_space", "region") &&
            hasNumber("x") && hasNumber("y") &&
            json.opt("coordinate_space") == "blender_screen_normalized_0_1000" &&
            json.opt("region") == "3d_viewport"
        "type_text" -> keys == setOf("type", "text") && hasText("text")
        "swipe" -> keys == setOf("type", "start_x", "start_y", "end_x", "end_y", "duration_ms") &&
            listOf("start_x", "start_y", "end_x", "end_y", "duration_ms").all(::hasNumber)
        "go_back" -> keys == setOf("type")
        "open_app" -> keys == setOf("type", "app") && hasText("app")
        "wait" -> keys == setOf("type", "milliseconds") &&
            (json.opt("milliseconds") as? Number)?.toLong()?.let { it in 1L..30000L } == true
        else -> false
    }
}

internal fun hasChatGptAssistantReplyFooter(lines: Collection<String>): Boolean {
    val labels = lines.map {
        it.lowercase().replace(Regex("[^a-z0-9]+"), " ").trim()
    }.filter { it.isNotBlank() }.toSet()
    return "copy" in labels && ("good response" in labels || "bad response" in labels)
}

internal fun shouldStartChatGptFullReplyRead(
    response: String,
    generating: Boolean,
    elapsedMillis: Long,
    stablePolls: Int,
    hasCompleteSupportedJson: Boolean = false,
    hasAssistantReplyFooter: Boolean = false
): Boolean {
    if (response.isBlank() || generating) return false

    // A complete object has already passed the strict supported-action/report
    // validator. It is safe to begin the boundary scroll immediately; waiting
    // for accessibility footer labels can deadlock on ChatGPT UI variants.
    if (hasCompleteSupportedJson) return true

    val stableFooter = hasAssistantReplyFooter && elapsedMillis >= 4500L && stablePolls >= 2
    val looksLikeStructuredProtocolFragment =
        hasDeviceActionMarker(response) ||
            response.trimStart().startsWith("{") ||
            response.contains("---REPORT---") ||
            response.contains("---ENDREPORT---")

    // Plain assistant prose retains the established 4.5 s / two-poll stability
    // gate. Partial JSON or marker envelopes must wait longer because a short
    // first token can look stable while the structured response is streaming.
    val stablePlainText = !looksLikeStructuredProtocolFragment &&
        elapsedMillis >= 4500L && stablePolls >= 2
    val stableStructuredFallback = looksLikeStructuredProtocolFragment &&
        elapsedMillis >= 12000L && stablePolls >= 5

    return stableFooter || stablePlainText || stableStructuredFallback
}

internal fun chatGptComposerStillContainsPrompt(composerText: String, prompt: String): Boolean {
    val normalisedPrompt = normaliseChatGptAnchor(prompt)
    return normalisedPrompt.isNotBlank() &&
        normaliseChatGptAnchor(composerText).contains(normalisedPrompt)
}

internal fun chatGptPromptIsVisible(lines: List<String>, promptAnchor: String): Boolean {
    val normalisedAnchor = normaliseChatGptAnchor(promptAnchor)
    return normalisedAnchor.isNotBlank() &&
        normaliseChatGptAnchor(lines.joinToString("")).contains(normalisedAnchor)
}

/**
 * Either unique per-task marker proves that the submitted user message is
 * visible. The end marker remains the only boundary used to extract assistant
 * text, so a start marker can scroll away without accepting older replies.
 */
internal fun chatGptTaskMessageMarkerVisible(
    lines: List<String>,
    promptStartAnchor: String,
    promptEndAnchor: String
): Boolean =
    chatGptPromptIsVisible(lines, promptStartAnchor) ||
        chatGptPromptIsVisible(lines, promptEndAnchor)

/**
 * The prompt must be visible before text is treated as a GPT reply. This avoids
 * mistaking the user's own long/split prompt for a stable assistant response.
 * Keep short code and bullet lines; only the pre-prompt content is discarded.
 */
internal fun extractFreshChatGptReplyLines(
    currentLines: List<String>,
    promptAnchor: String
): List<String> {
    val normalisedAnchor = normaliseChatGptAnchor(promptAnchor)
    if (normalisedAnchor.isBlank()) return emptyList()
    // The exact new prompt is the boundary: content before it is old chat,
    // while identical text after it may be valid repeated instructions/code.
    val freshLines = currentLines.filter { it.isNotBlank() }
    val normalisedLines = freshLines.map { normaliseChatGptAnchor(it) }
    val anchorStart = normalisedLines.joinToString("").indexOf(normalisedAnchor)
    if (anchorStart < 0) return emptyList()

    val anchorEnd = anchorStart + normalisedAnchor.length
    var consumedBeforeLine = 0
    for (index in normalisedLines.indices) {
        val lineLength = normalisedLines[index].length
        if (anchorEnd <= consumedBeforeLine + lineLength) {
            val charactersConsumedOnLine = (anchorEnd - consumedBeforeLine).coerceIn(0, lineLength)
            return buildList {
                val sameLineTail = textAfterNonWhitespaceCharacters(
                    freshLines[index],
                    charactersConsumedOnLine
                )
                if (sameLineTail.isNotBlank()) add(sameLineTail)
                addAll(freshLines.drop(index + 1).filter { it.isNotBlank() })
            }
        }
        consumedBeforeLine += lineLength
    }
    return emptyList()
}

/** Remove only the repeated viewport overlap; preserve repeated text elsewhere. */
private fun appendChatGptPageWithoutOverlap(target: MutableList<String>, page: List<String>) {
    val cleanPage = page.map { it.trim() }.filter { it.isNotEmpty() }
    if (cleanPage.isEmpty()) return
    val targetNormalised = target.map { normaliseChatGptAnchor(it) }
    val pageNormalised = cleanPage.map { normaliseChatGptAnchor(it) }
    val maxOverlap = minOf(targetNormalised.size, pageNormalised.size, 30)
    var overlap = 0
    for (candidate in maxOverlap downTo 1) {
        if (targetNormalised.takeLast(candidate) == pageNormalised.take(candidate)) {
            overlap = candidate
            break
        }
    }
    target.addAll(cleanPage.drop(overlap))
}

internal fun mergeChatGptReplyPages(
    pagesBottomToTop: List<List<String>>,
    promptAnchor: String,
    maxChars: Int = 24000
): ChatGptReplyMerge {
    val normalisedAnchor = normaliseChatGptAnchor(promptAnchor)
    if (normalisedAnchor.isBlank() || maxChars <= 0) {
        return ChatGptReplyMerge("", promptBoundaryFound = false)
    }

    val collected = mutableListOf<String>()
    var boundaryFound = false
    for (page in pagesBottomToTop.asReversed()) {
        if (!boundaryFound) {
            val normalisedLines = page.map { normaliseChatGptAnchor(it) }
            val anchorStart = normalisedLines.joinToString("").indexOf(normalisedAnchor)
            if (anchorStart < 0) continue

            boundaryFound = true
            val anchorEnd = anchorStart + normalisedAnchor.length
            var consumedBeforeLine = 0
            var anchorEndLine = -1
            var charactersConsumedOnEndLine = 0
            for (index in normalisedLines.indices) {
                val lineLength = normalisedLines[index].length
                if (anchorEnd <= consumedBeforeLine + lineLength) {
                    anchorEndLine = index
                    charactersConsumedOnEndLine = (anchorEnd - consumedBeforeLine).coerceIn(0, lineLength)
                    break
                }
                consumedBeforeLine += lineLength
            }
            val responseLines = if (anchorEndLine >= 0) {
                buildList {
                    val sameLineTail = textAfterNonWhitespaceCharacters(
                        page[anchorEndLine],
                        charactersConsumedOnEndLine
                    )
                    if (sameLineTail.isNotBlank()) add(sameLineTail)
                    addAll(page.drop(anchorEndLine + 1))
                }
            } else {
                emptyList()
            }
            appendChatGptPageWithoutOverlap(collected, responseLines)
        } else {
            appendChatGptPageWithoutOverlap(collected, page)
        }
    }

    if (!boundaryFound) return ChatGptReplyMerge("", promptBoundaryFound = false)
    val completeText = collected.joinToString("\n")
    if (completeText.length <= maxChars) {
        return ChatGptReplyMerge(completeText, promptBoundaryFound = true)
    }

    val marker = "\n[…middle of the GPT reply omitted to fit the handoff limit…]\n"
    if (maxChars <= marker.length) {
        return ChatGptReplyMerge(completeText.take(maxChars), promptBoundaryFound = true)
    }
    val available = maxChars - marker.length
    val head = (available * 2) / 3
    val bounded = completeText.take(head) + marker + completeText.takeLast(available - head)
    return ChatGptReplyMerge(bounded, promptBoundaryFound = true)
}

private const val MAX_CHATGPT_REPLY_SCROLL_PAGES = 18
private const val MAX_CHATGPT_ACCESSIBILITY_TREE_NODES = 1200

private val ZERO_TAP_NON_TARGET_PACKAGE_FRAGMENTS = setOf(
    "com.android.systemui",
    "launcher",
    "inputmethod",
    "keyboard",
    "honeyboard",
    "documentsui",
    "filemanager",
    "myfiles",
    "settings",
    "sidegesture",
    "onehand",
    "goodlock",
    "themepark",
    "keysafe",
    "navstar",
    "quickstar",
    "lockstar",
    "wonderland",
    "edgepanel",
    "taskedge"
)

/**
 * System/OEM gesture and customisation screens must never become the app
 * ZeroTap returns to between autonomous steps. In particular, Samsung
 * One Hand Operation+ uses a sidegesture package, not a package name that
 * contains "settings".
 */
internal fun shouldRememberExternalPackage(
    packageName: String,
    ownPackageName: String,
    assistantPackages: Set<String>
): Boolean {
    val normalized = packageName.lowercase()
    if (normalized.isBlank() ||
        normalized == ownPackageName.lowercase() ||
        assistantPackages.any { it.equals(packageName, ignoreCase = true) }
    ) return false
    return ZERO_TAP_NON_TARGET_PACKAGE_FRAGMENTS.none { normalized.contains(it) }
}

internal class ZeroTapAutomationGate {
    @Volatile private var generation = 0L
    @Volatile private var stopped = true

    @Synchronized
    fun begin(): Long {
        generation += 1L
        stopped = false
        return generation
    }

    @Synchronized
    fun stop(): Long {
        generation += 1L
        stopped = true
        return generation
    }

    fun currentGeneration(): Long = generation
    fun isCurrent(token: Long): Boolean = !stopped && generation == token
}
/**
 * User-enabled Android accessibility bridge.
 * Screen text is queried only on demand; no background capture or upload.
 * The accessibility overlay lets the user read and act on another app without
 * switching away from ChatGPT, Gemini, or Godot.
 */
internal fun isExactVisibleControlLabelMatch(requestedLabel: String, candidateLabel: String?): Boolean {
    val requested = requestedLabel.trim()
    val candidate = candidateLabel?.trim().orEmpty()
    return requested.isNotEmpty() && candidate.isNotEmpty() &&
        requested.equals(candidate, ignoreCase = true)
}

internal fun uniqueVisibleControlTargetKey(candidateKeys: List<String>): String? =
    candidateKeys.filter { it.isNotBlank() }.distinct().singleOrNull()

internal fun isExpectedForegroundPackage(actualPackage: String?, expectedPackage: String?): Boolean {
    val actual = actualPackage?.trim().orEmpty()
    val expected = expectedPackage?.trim().orEmpty()
    return actual.isNotEmpty() && expected.isNotEmpty() &&
        actual.equals(expected, ignoreCase = true)
}

class ZeroTapAccessibilityService : AccessibilityService() {
    private var windowManager: WindowManager? = null
    private var bubble: LinearLayout? = null
    private var bubbleStatus: TextView? = null
    private var bubbleStop: TextView? = null
    private var panel: LinearLayout? = null
    private var panelResult: TextView? = null
    private var panelActivityLog: TextView? = null
    private var panelRunSummary: TextView? = null
    private var activityStatus: String = "Ready"
    private var currentTaskSummary: String = ""
    private var currentActionSummary: String = "Ready"
    private var latestUpdateSummary: String = "Waiting for a task"
    private var runStateSummary: String = "Ready"
    private val activityHistory = mutableListOf<String>()
    private var typeInput: EditText? = null
    private var tapInput: EditText? = null
    private var focusedTargetInput: AccessibilityNodeInfo? = null
    private var panelLayoutParams: WindowManager.LayoutParams? = null
    private val textRecognizer by lazy { TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS) }
    private val visionExecutor = Executors.newSingleThreadExecutor()
    private val groqExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    @Volatile private var visionBusy = false
    @Volatile private var autonomousRunActive = false
    private val automationGate = ZeroTapAutomationGate()
    // Visual actions remain disarmed until a user-started autonomous run begins.
    private val visualActionsStopped = AtomicBoolean(true)
    // Prevent overlapping device gestures; released only by Android's terminal callback.
    private val visualGestureInFlight = AtomicBoolean(false)
    private var chatGptSessionGeneration = 0L
    private var chatGptNewChatClicked = false
    private var chatGptBlankChatVerificationAttempts = 0
    private var chatGptLastBlankChatBlockReason = ""
    private var chatGptWelcomeOcrInFlight = false
    private var chatGptActive = false
    private fun isAutomationCurrent(generation: Long): Boolean = automationGate.isCurrent(generation)
    private var chatGptPackageName: String? = null
    private val knownAssistantPackages = mutableSetOf<String>()
    private var chatGptPrompt = ""
    private var chatGptPromptUuid = ""
    private var chatGptShareExtraText: String? = null
    private var chatGptLaunchPath = LaunchPath.NORMAL_NEW_CHAT
    private var chatGptComposerCheckCounter = 0
    private var chatGptPromptExpandAttempted = false
    private var chatGptPromptExpandVerified = false
    private var chatGptPromptExpandPendingVerification = false
    private var chatGptStartedAt = 0L
    private var chatGptLastSnapshot = ""
    private var chatGptStablePolls = 0
    private var chatGptPolls = 0
    private var chatGptAwaitingSubmission = false
    private var chatGptSubmissionChecks = 0
    private var chatGptSendAttempts = 0
    private var chatGptSendActionAccepted = false
    private var chatGptUserMessageVisible = false
    private var chatGptSubmissionVerified = false
    private var chatGptImageHandoffPending = false
    private var chatGptImageTextFallbackUsed = false
    private var chatGptImageNotAttached = false
    private var chatGptTextOnlyFallbackPrompt = ""
    private var chatGptResultCallback: ((String) -> Unit)? = null
    private val chatGptReplyPages = mutableListOf<List<String>>()
    private var chatGptReplyScrollAttempts = 0
    private var chatGptReplyReading = false
    private var chatGptReplyLastPage: List<String>? = null
    private var chatGptReplyRepeatedPages = 0
    private var chatGptReplyPromptAnchor = ""
    private var chatGptReplyPromptStartAnchor = ""
    private var chatGptPromptExpandAttempts = 0
    private var chatGptPromptExpansionLogged = false
    private var chatGptPromptBoundaryMissingSinceMs = 0L
    private var chatGptReplyRootRetries = 0
    private var chatGptReplyPositioningAttempts = 0
    private var chatGptReplyPositioningLastPage: List<String>? = null
    private var chatGptReplyPositioningRepeatedPages = 0
    @Volatile private var lastExternalPackageName: String? = null
    // Keep only the latest fresh Blender frame for the immediate, user-started GPT handoff.
    @Volatile private var pendingBlenderScreenshotJpeg: ByteArray? = null
    @Volatile private var pendingBlenderScreenshotCapturedAtMillis = 0L
    @Volatile private var pendingBlenderScreenshotPackageName: String? = null
    @Volatile private var pendingBlenderScreenshotGrounding: BlenderScreenshotGrounding? = null
    @Volatile private var pendingBlenderScreenshotOcrLines: List<BlenderScreenshotOcrLine> = emptyList()
    @Volatile private var pendingBlenderScreenshotOcrStatus: String = "unavailable"
    private var chatGptSharedScreenshotFile: File? = null
    private var chatGptSharedScreenshotUri: Uri? = null
    private data class SharedScreenshotHandle(val file: File, val uri: Uri)

    override fun onServiceConnected() {
        instance = this
        // Keep both specialist apps out of the remembered workspace target list.
        packageManager.getInstalledApplications(0).forEach { app ->
            val label = packageManager.getApplicationLabel(app).toString()
            if (label.contains("ChatGPT", true) || label.contains("Gemini", true)) {
                knownAssistantPackages.add(app.packageName)
            }
        }
        val checkpoint = getSharedPreferences("zerotap_autonomous_checkpoint", MODE_PRIVATE)
        if (checkpoint.getBoolean("in_progress", false)) {
            autonomousRunActive = true
            automationGate.begin()
            currentTaskSummary = safeOverlayText(checkpoint.getString("task", "").orEmpty(), 120)
            currentActionSummary = "Resuming saved task"
            latestUpdateSummary = "Restored from saved checkpoint"
            runStateSummary = "Recovering"
        }
        showFloatingAssistant()
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        val eventPackage = event?.packageName?.toString() ?: return
        // Read ChatGPT only while a user-started delegation is active.
        if (chatGptActive && eventPackage == chatGptPackageName) {
            mainHandler.removeCallbacks(chatGptPollRunnable)
            mainHandler.postDelayed(chatGptPollRunnable, CHATGPT_ACCESSIBILITY_EVENT_POLL_DELAY_MS)
            return
        }

        // Remember the app the user was working in before opening ZeroTap.
        // Ignore ZeroTap itself, ChatGPT, Android system UI, launchers and keyboards.
        if (shouldRememberExternalPackage(eventPackage, packageName, knownAssistantPackages) &&
            eventPackage != chatGptPackageName
        ) {
            if (lastExternalPackageName != eventPackage) {
                lastExternalPackageName = eventPackage
                val appLabel = try {
                    packageManager.getApplicationLabel(packageManager.getApplicationInfo(eventPackage, 0)).toString()
                } catch (_: Exception) {
                    eventPackage
                }
                postActivity("App in focus: $appLabel")
            }
        }
    }
    override fun onInterrupt() {
        // If Android suspends accessibility, immediately invalidate pending actions.
        visualActionsStopped.set(true)
        cancelActiveAutomation()
    }

    private fun isRestrictedScreenOrAction(
        root: AccessibilityNodeInfo?,
        actionLabel: String = "",
        assistantMessageSubmission: Boolean = false
    ): Boolean {
        // ChatGPT UI chrome can contain unrelated ad/payment wording. The
        // policy helper scopes this exception to the active ChatGPT handoff only.
        if (root?.packageName?.toString()?.equals(packageName, ignoreCase = true) == true) return false
        if (ZeroTapSafetyPolicy.isRestrictedAction(actionLabel)) return true
        if (root == null) return false
        val visibleText = StringBuilder()
        var visited = 0
        fun collect(node: AccessibilityNodeInfo?) {
            if (node == null || visited >= 400) return
            visited++
            node.text?.toString()?.takeIf { it.isNotBlank() }?.let { visibleText.append(it).append('\n') }
            node.contentDescription?.toString()?.takeIf { it.isNotBlank() }?.let { visibleText.append(it).append('\n') }
            node.viewIdResourceName?.takeIf { it.isNotBlank() }?.let { visibleText.append(it).append('\n') }
            for (index in 0 until node.childCount) {
                val child = node.getChild(index) ?: continue
                collect(child)
                child.recycle()
                if (visited >= 400) break
            }
        }
        collect(root)
        return if (assistantMessageSubmission) {
            ZeroTapSafetyPolicy.isRestrictedScreenForAssistantMessageSubmission(
                packageName = root.packageName?.toString(),
                handoffPackageName = chatGptPackageName,
                handoffActive = chatGptActive,
                visibleScreenText = visibleText.toString()
            )
        } else {
            ZeroTapSafetyPolicy.isRestrictedScreenForPackage(
                packageName = root.packageName?.toString(),
                handoffPackageName = chatGptPackageName,
                handoffActive = chatGptActive,
                visibleScreenText = visibleText.toString()
            )
        }
    }

    /**
     * A screen that cannot be verified is not safe to inspect or manipulate.
     * This check is shared by screenshot, gesture and assistant handoff routes.
     */
    private fun foregroundScreenCaptureBlockCode(): Int? {
        val root = windows.firstOrNull {
            it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION && it.isActive
        }?.root ?: windows.firstOrNull {
            it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION
        }?.root ?: rootInActiveWindow
        if (root == null) {
            postActivity("Blocked: current screen could not be verified")
            return classifyForegroundScreenBlock(hasVerifiableRoot = false, restricted = false)
        }
        val restricted = try {
            isRestrictedScreenOrAction(root)
        } finally {
            root.recycle()
        }
        if (restricted) postActivity("Blocked: purchase or payment screen detected")
        return classifyForegroundScreenBlock(hasVerifiableRoot = true, restricted = restricted)
    }

    private fun isForegroundScreenRestricted(): Boolean =
        foregroundScreenCaptureBlockCode() != null

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()

    /**
     * Keeps the overlay useful without exposing screen dumps, prompts, credentials
     * or typed field contents. MainActivity sends short progress events here.
     */
    private fun safeOverlayText(value: String, limit: Int = 120): String =
        value
            .replace(Regex("""[\w.+-]+@[\w.-]+\.[A-Za-z]{2,}"""), "[email hidden]")
            .replace(Regex("""\b(?:\d[ -]?){13,19}\b"""), "[number hidden]")
            .replace(Regex("""(?i)(password|passcode|api[_ -]?key)\s*[:=]\s*\S+"""), "$1: [hidden]")
            .replace(Regex("""\s+"""), " ")
            .trim()
            .take(limit)
            .ifBlank { "Not available" }

    private fun isOverlayBusy(): Boolean = autonomousRunActive || chatGptActive || visionBusy

    private fun refreshRunSummaryViews() {
        panelRunSummary?.text = buildString {
            append("STATE   ").append(runStateSummary)
            append("\nTASK    ").append(currentTaskSummary.ifBlank { "No task details available" })
            append("\nNOW     ").append(currentActionSummary)
            append("\nLATEST  ").append(latestUpdateSummary)
        }
        panelActivityLog?.text = activityHistory.takeLast(20).joinToString("\n")
    }

    private fun refreshFloatingAssistant() {
        val busy = isOverlayBusy()
        bubbleStatus?.apply {
            text = if (busy) "● " + currentActionSummary.take(24) else "ZeroTap • " + currentActionSummary.take(18)
            contentDescription = if (busy) {
                "ZeroTap running. Current action: " + currentActionSummary + ". Tap to expand task details."
            } else {
                "ZeroTap status: " + currentActionSummary + ". Tap to open the activity panel."
            }
        }
        bubbleStop?.apply {
            isEnabled = busy
            contentDescription = if (busy) "Stop ZeroTap immediately" else "No active ZeroTap run"
            setTextColor(if (busy) 0xFFFFFFFF.toInt() else 0xFF9AAAC0.toInt())
            background = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadius = dp(16).toFloat()
                setColor(if (busy) 0xFFC62828.toInt() else 0xFF29384B.toInt())
                setStroke(dp(1), if (busy) 0xFFFFB7B7.toInt() else 0xFF43536A.toInt())
            }
        }
        bubble?.background = GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = dp(22).toFloat()
            setColor(if (busy) 0xEE301F27.toInt() else 0xEE17304C.toInt())
            setStroke(dp(1), if (busy) 0xFFFFB8B8.toInt() else 0xFF8DBBFF.toInt())
        }
    }

    /**
     * Adds a user-visible status event. Callers must pass short action summaries,
     * never screen dumps, prompts, credentials, or typed field contents.
     */
    fun postActivity(message: String) {
        val safeMessage = safeOverlayText(message, 140)
        mainHandler.post {
            activityStatus = safeMessage
            currentActionSummary = safeMessage.take(100)
            latestUpdateSummary = safeMessage.take(120)
            runStateSummary = when {
                safeMessage.contains("blocked", ignoreCase = true) -> "Safety blocked"
                safeMessage.contains("stopped", ignoreCase = true) -> "Stopped"
                safeMessage.contains("paused", ignoreCase = true) -> "Paused"
                safeMessage.contains("recover", ignoreCase = true) ||
                    safeMessage.contains("retry", ignoreCase = true) -> "Recovering"
                isOverlayBusy() -> "Running"
                else -> "Ready"
            }
            val stamp = android.text.format.DateFormat.format("HH:mm:ss", System.currentTimeMillis())
            val activityEvent = "$stamp  $safeMessage"
            activityHistory.add(activityEvent)
            // Persist events immediately; retain a larger in-memory tail for the floating activity panel.
            (application as? ZeroTapDiagnosticsApplication)?.recordActivityEvent(activityEvent)
            while (activityHistory.size > 1000) activityHistory.removeAt(0)
            refreshRunSummaryViews()
            refreshFloatingAssistant()
            if (bubble == null && panel == null) showFloatingAssistant()
        }
    }

    private fun refreshActivityLog() {
        refreshRunSummaryViews()
    }

    private fun safeAddView(view: View, params: WindowManager.LayoutParams): Boolean {
        val manager = windowManager ?: return false
        return try {
            manager.addView(view, params)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun safeRemoveView(view: View?) {
        if (view == null) return
        try {
            windowManager?.removeView(view)
        } catch (_: Exception) {
            // The overlay may already have been detached by Android/service shutdown.
        }
    }

    /** Called when MainActivity begins a new user-authorised autonomous run. */
    fun beginAutonomousRun(task: String = "") {
        visualActionsStopped.set(false)
        automationGate.begin()
        autonomousRunActive = true
        if (task.isNotBlank()) currentTaskSummary = safeOverlayText(task, 120)
        currentActionSummary = "Starting task"
        latestUpdateSummary = "Task accepted by the on-device coordinator"
        runStateSummary = "Running"
        if (bubble == null) showFloatingAssistant()
        refreshRunSummaryViews()
        refreshFloatingAssistant()
    }

    /** Invalidate queued tasks synchronously so callbacks cannot revive after Stop. */
    fun cancelActiveAutomation() {
        visualActionsStopped.set(true)
        automationGate.stop()
        autonomousRunActive = false
        chatGptActive = false
        runStateSummary = "Stopped"
        currentActionSummary = "Stopped by user"
        latestUpdateSummary = "No further actions will be taken"
        mainHandler.removeCallbacks(chatGptPollRunnable)
        chatGptSessionGeneration = 0L
        chatGptPackageName = null
        chatGptPrompt = ""
        chatGptReplyReading = false
        chatGptReplyPages.clear()
        chatGptReplyLastPage = null
        chatGptReplyRepeatedPages = 0
        chatGptReplyPromptAnchor = ""
        chatGptReplyPromptStartAnchor = ""
        chatGptPromptExpandAttempts = 0
        chatGptPromptExpansionLogged = false
        chatGptPromptBoundaryMissingSinceMs = 0L
        chatGptResultCallback = null
        visionBusy = false
        VisionPsy2Model.active?.cancelCurrentInference()
        focusedTargetInput?.recycle()
        focusedTargetInput = null
        refreshFloatingAssistant()
        postActivity("Stopped by user")
    }

    private fun requestEmergencyStop() {
        cancelActiveAutomation()
        panel?.let { safeRemoveView(it) }
        panel = null
        panelLayoutParams = null
        panelResult = null
        panelActivityLog = null
        panelRunSummary = null
        typeInput = null
        tapInput = null
        showFloatingAssistant()
        val stopIntent = Intent(this, MainActivity::class.java).apply {
            action = MainActivity.ACTION_STOP_AUTONOMOUS_TASK
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        try {
            startActivity(stopIntent)
        } catch (_: Exception) {
            postActivity("Emergency stop requested. Open ZeroTap to confirm the stopped state.")
        }
    }

    private fun showFloatingAssistant() {
        if (bubble != null) return
        windowManager = getSystemService(WINDOW_SERVICE) as WindowManager
        val chip = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(6), dp(5), dp(6), dp(5))
        }
        val statusLabel = TextView(this).apply {
            textSize = 11f
            maxLines = 2
            setTextColor(0xFFFFFFFF.toInt())
            gravity = Gravity.CENTER_VERTICAL or Gravity.START
            setPadding(dp(10), dp(7), dp(8), dp(7))
            setOnClickListener { showPanel() }
            setOnLongClickListener {
                if (isOverlayBusy()) requestEmergencyStop() else showPanel()
                true
            }
        }
        val stopControl = TextView(this).apply {
            text = "STOP"
            textSize = 10f
            gravity = Gravity.CENTER
            setPadding(dp(8), 0, dp(8), 0)
            setOnClickListener {
                if (isOverlayBusy()) requestEmergencyStop()
            }
        }
        chip.addView(statusLabel, LinearLayout.LayoutParams(0, dp(46), 1f))
        chip.addView(stopControl, LinearLayout.LayoutParams(dp(58), dp(42)))
        val params = WindowManager.LayoutParams(
            dp(258), dp(56),
            WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.END
            x = dp(12)
            y = dp(170)
        }

        var downRawX = 0f
        var downRawY = 0f
        var startX = params.x
        var startY = params.y
        var dragging = false
        var longPressTriggered = false
        val touchSlop = android.view.ViewConfiguration.get(this).scaledTouchSlop
        val longPressTimeout = android.view.ViewConfiguration.getLongPressTimeout().toLong()
        val longPressRunnable = Runnable {
            if (!dragging && statusLabel.isPressed) {
                longPressTriggered = true
                statusLabel.performLongClick()
            }
        }
        statusLabel.setOnTouchListener { view, event ->
            when (event.actionMasked) {
                android.view.MotionEvent.ACTION_DOWN -> {
                    downRawX = event.rawX
                    downRawY = event.rawY
                    startX = params.x
                    startY = params.y
                    dragging = false
                    longPressTriggered = false
                    view.isPressed = true
                    mainHandler.removeCallbacks(longPressRunnable)
                    mainHandler.postDelayed(longPressRunnable, longPressTimeout)
                    true
                }
                android.view.MotionEvent.ACTION_MOVE -> {
                    val deltaX = event.rawX - downRawX
                    val deltaY = event.rawY - downRawY
                    if (!dragging && (kotlin.math.abs(deltaX) > touchSlop || kotlin.math.abs(deltaY) > touchSlop)) {
                        dragging = true
                        mainHandler.removeCallbacks(longPressRunnable)
                        view.isPressed = false
                    }
                    if (dragging) {
                        val maxX = (resources.displayMetrics.widthPixels - chip.width).coerceAtLeast(0)
                        val maxY = (resources.displayMetrics.heightPixels - chip.height).coerceAtLeast(0)
                        params.x = (startX - deltaX.toInt()).coerceIn(0, maxX)
                        params.y = (startY + deltaY.toInt()).coerceIn(0, maxY)
                        try { windowManager?.updateViewLayout(chip, params) } catch (_: Exception) { }
                    }
                    true
                }
                android.view.MotionEvent.ACTION_UP -> {
                    mainHandler.removeCallbacks(longPressRunnable)
                    val wasDragging = dragging
                    val wasLongPress = longPressTriggered
                    dragging = false
                    view.isPressed = false
                    if (!wasDragging && !wasLongPress) view.performClick()
                    longPressTriggered = false
                    true
                }
                android.view.MotionEvent.ACTION_CANCEL -> {
                    mainHandler.removeCallbacks(longPressRunnable)
                    view.isPressed = false
                    dragging = false
                    longPressTriggered = false
                    true
                }
                else -> false
            }
        }
        if (!safeAddView(chip, params)) return
        bubble = chip
        bubbleStatus = statusLabel
        bubbleStop = stopControl
        refreshFloatingAssistant()
    }

    private fun showPanel() {
        if (panel != null) return
        rememberFocusedInput()
        bubble?.let { safeRemoveView(it) }
        bubble = null
        bubbleStatus = null
        bubbleStop = null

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

        panelRunSummary = TextView(this).apply {
            textSize = 12f
            maxLines = 8
            setTextColor(0xFFE4ECF8.toInt())
            setPadding(dp(10), dp(10), dp(10), dp(10))
            background = GradientDrawable().apply {
                setColor(0xFF142438.toInt())
                cornerRadius = dp(12).toFloat()
                setStroke(dp(1), 0xFF324B69.toInt())
            }
        }
        root.addView(panelRunSummary, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT
        ).apply { topMargin = dp(6) })
        refreshRunSummaryViews()

        root.addView(makeButton("STOP RUNNING  •  EMERGENCY STOP") { requestEmergencyStop() }.apply {
            textSize = 13f
            setTextColor(0xFFFFFFFF.toInt())
            backgroundTintList = android.content.res.ColorStateList.valueOf(0xFFC62828.toInt())
        }, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT, dp(46)
        ).apply { topMargin = dp(6) })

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

        val activityScroll = ScrollView(this).apply {
            isFillViewport = true
            setBackgroundColor(0xFF182536.toInt())
            addView(TextView(this@ZeroTapAccessibilityService).apply {
                textSize = 11f
                setTextColor(0xFFD5E0EF.toInt())
                setPadding(dp(8), dp(8), dp(8), dp(8))
                panelActivityLog = this
                text = activityHistory.takeLast(20).joinToString("\n").ifBlank { "Activity will appear here while ZeroTap works." }
            })
        }
        root.addView(activityScroll, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT, dp(116)
        ).apply { topMargin = dp(8) })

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
        if (!safeAddView(root, params)) { showFloatingAssistant(); return }
        panel = root
        panelLayoutParams = params
        refreshRunSummaryViews()
    }

    private fun launchTaskCoordinator(request: String) {
        panel?.let { safeRemoveView(it) }
        // Keep the compact activity bubble visible while MainActivity coordinates
        // work across other apps. It remains a normal user-dismissable overlay.
        panel = null
        panelLayoutParams = null
        panelResult = null
        panelActivityLog = null
        panelRunSummary = null
        typeInput = null
        tapInput = null
        showFloatingAssistant()

        val intent = Intent(this, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            putExtra(MainActivity.EXTRA_AUTONOMOUS_TASK, request)
        }
        try { startActivity(intent) } catch (error: Exception) {
            showFloatingAssistant()
            showPanel()
            panelResult?.text = "Could not start the task coordinator: ${error.localizedMessage ?: "unknown error"}"
        }
    }

    private fun runGroqDirectRequest(
        prompt: String,
        generation: Long
    ): Boolean {
        val preferences = getSharedPreferences(GroqApiSettings.PREFS_NAME, MODE_PRIVATE)
        if (!preferences.getBoolean(GroqApiSettings.KEY_ENABLED, false)) return false
        val apiKey = preferences.getString(GroqApiSettings.KEY_API_KEY, "").orEmpty().trim()
        if (apiKey.isBlank()) return false
        val model = preferences.getString(
            GroqApiSettings.KEY_MODEL,
            GroqApiClient.DEFAULT_MODEL
        ) ?: GroqApiClient.DEFAULT_MODEL

        val screenReport = buildTextOnlyScreenReport(
            "Direct Groq API mode sends accessibility-visible text only; no screenshot or image is uploaded."
        )
        if (screenReport.startsWith("SAFETY_BLOCKED:")) {
            panelResult?.text = "Blocked by ZeroTap's purchase/payment safety policy. No screen context was sent."
            postActivity("Groq request blocked by payment-screen safety policy")
            return true
        }
        val userMessage = "$prompt\n\n$screenReport"
        visionBusy = true
        panelResult?.text = "Consulting Groq API ($model)…"
        postActivity("Sending direct request to Groq API")
        groqExecutor.execute {
            val response = GroqApiClient.complete(
                apiKey = apiKey,
                model = model,
                systemPrompt = GroqApiClient.ZERO_TAP_SYSTEM_PROMPT,
                userMessage = userMessage
            )
            mainHandler.post {
                if (!isAutomationCurrent(generation)) return@post
                visionBusy = false
                if (response.isSuccess) {
                    val answer = response.content.orEmpty()
                    panelResult?.text = answer.take(12000)
                    postActivity("Groq API response received: " + answer.take(72))
                } else {
                    val message = "Groq API request failed: " +
                        (response.errorMessage ?: "Unknown API error.")
                    panelResult?.text = message + "\n\nNo further action was taken. Check the API key, model, network or rate limit."
                    postActivity(message)
                }
            }
        }
        return true
    }

    private fun runPanelCommand() {
        val request = typeInput?.text?.toString()?.trim().orEmpty()
        if (request.isBlank()) {
            panelResult?.text = "Type a request first."
            return
        }
        if (visionBusy) {
            panelResult?.text = "ZeroTap is already working. Stop the current task before starting another."
            return
        }
        val generation = automationGate.begin()

        // GPT, not the optional local model, owns natural-language development decisions.
        // Local models remain available only for private on-device screen analysis.

        // Explicit GPT requests always use the ChatGPT handoff. Do not let the
        // local model reduce a full sentence to open_app/read_screen and lose the task.
        val asksForChatGpt = Regex(
            "\\b(open|use|ask|tell|send to|talk to|switch to)\\b.{0,32}\\b(chat ?gpt|gpt|chatgpt)\\b|\\b(chat ?gpt|gpt|chatgpt)\\b.{0,32}\\b(continue|help|look|read|analyse|analyze|fix|improve|do)\\b",
            RegexOption.IGNORE_CASE
        ).containsMatchIn(request)
        if (asksForChatGpt) {
            // When the user explicitly tells ZeroTap to type a message into GPT,
            // send that message verbatim. Do not send the instruction describing
            // the automation itself, and do not add a screen-analysis preamble.
            val directMessage = Regex(
                """\btype\s+["“']?(.+?)["”']?\s+(?:into|in)\s+(?:it|chat ?gpt|gpt|the chat|the conversation)\b""",
                RegexOption.IGNORE_CASE
            ).find(request)?.groupValues?.getOrNull(1)?.trim()?.trim('"', '\'', '“', '”')

            if (!directMessage.isNullOrBlank()) {
                panelResult?.text = "Opening ChatGPT and sending: $directMessage"
                startChatGptTask(directMessage, generation = generation)
            } else {
                val prompt = buildString {
                    append("Please carry out this user instruction using the current conversation context: ")
                    append(request)
                    append("\n\nYou are assisting through ZeroTap on Android. Proceed autonomously with sensible assumptions; do not ask the user for advice or choices. For Godot work, provide concrete targeted changes and the exact next action. If code changes are appropriate, provide a complete patch or replacement section.")
                }
                analyseScreenThenAskChatGpt(prompt, generation = generation)
            }
            return
        }

        // Every other non-empty panel request uses the same GPT-first coordinator.
        // This includes read-screen requests and basic device commands such as open,
        // tap, type, swipe and back; local models may observe screens but never plan
        // or dispatch task actions independently.
        if (shouldUseGptGodotHandoff(request)) {
            panelResult?.text = "Handing your task to the GPT-first coordinator…"
            postActivity("User task routed through the GPT-first Android coordinator")
            launchTaskCoordinator(request)
            return
        }
        val model = LocalLanguageModel.active
        if (model == null) {
            panelResult?.text = when {
                request.startsWith("type ", true) -> {
                    val value = request.substringAfter(' ')
                    if (typeIntoFocusedField(value)) "Text entered." else "Focus a text field before opening ZeroTap."
                }
                request.equals("controls", true) || request.equals("list controls", true) ||
                    request.equals("inspect controls", true) -> describeInteractiveControls()
                request.startsWith("tap ", true) || request.startsWith("click ", true) -> {
                    val label = request.substringAfter(' ').trim()
                    val coordinates = Regex("""^(-?\d+(?:\.\d+)?)\s*[, ]\s*(-?\d+(?:\.\d+)?)$""").matchEntire(label)
                    if (coordinates != null) {
                        val ok = tapAt(coordinates.groupValues[1].toFloat(), coordinates.groupValues[2].toFloat())
                        if (ok) "Coordinate tap dispatched." else "Coordinate tap rejected or failed."
                    } else {
                        if (clickVisibleTextInCurrentApp(label)) "Accessibility accepted a tap on $label." else "Tap rejected: the current app could not be verified or the control was unavailable."
                    }
                }
                request.startsWith("swipe ", true) -> {
                    val values = Regex("""-?\d+(?:\.\d+)?""").findAll(request).map { it.value.toFloat() }.toList()
                    if (values.size < 4) {
                        "Use: swipe startX,startY to endX,endY"
                    } else {
                        val ok = swipe(values[0], values[1], values[2], values[3])
                        if (ok) "Swipe dispatched." else "Swipe rejected or failed."
                    }
                }
                request.equals("back", true) || request.equals("go back", true) -> {
                    performGlobalAction(GLOBAL_ACTION_BACK)
                    "Went back."
                }
                else -> "Import the local AI model to understand full English requests."
            }
            return
        }
        // Bind any model-proposed control tap to the app visible when planning began.
        // clickVisibleText re-checks this package immediately before dispatch.
        val observedPackage = currentForegroundApplicationPackageName()
        visionBusy = true
        panelResult?.text = "Thinking on this phone…"
        visionExecutor.execute {
            try {
                if (!isAutomationCurrent(generation)) return@execute
                val raw = model.understand(request)
                if (!isAutomationCurrent(generation)) return@execute
                val json = raw.substring(raw.indexOf('{'), raw.lastIndexOf('}') + 1)
                val plan = org.json.JSONObject(json)
                val actions = plan.optJSONArray("actions") ?: org.json.JSONArray()
                val results = mutableListOf<String>()
                val reply = plan.optString("reply", "").trim()
                // One model turn may execute at most one action. Re-observe before requesting another.
                for (i in 0 until minOf(actions.length(), 1)) {
                    if (!isAutomationCurrent(generation)) return@execute
                    val action = actions.optJSONObject(i) ?: continue
                    when (action.optString("type")) {
                        "read_screen" -> results.add(readVisibleText())
                        "type_text" -> {
                            val value = action.optString("text")
                            results.add(if (typeIntoFocusedField(value)) "Text entered." else "No focused text field found.")
                        }
                        "describe_controls" -> results.add(describeInteractiveControls())
                        "tap_at" -> {
                            val x = action.optDouble("x", Double.NaN).toFloat()
                            val y = action.optDouble("y", Double.NaN).toFloat()
                            val ok = x.isFinite() && y.isFinite() && tapAt(x, y)
                            results.add(if (ok) "Coordinate tap dispatched." else "Coordinate tap rejected or failed.")
                        }
                        "swipe" -> {
                            val sx = action.optDouble("start_x", Double.NaN).toFloat()
                            val sy = action.optDouble("start_y", Double.NaN).toFloat()
                            val ex = action.optDouble("end_x", Double.NaN).toFloat()
                            val ey = action.optDouble("end_y", Double.NaN).toFloat()
                            val duration = action.optLong("duration_ms", 350L).coerceIn(120L, 1200L)
                            val ok = listOf(sx, sy, ex, ey).all { it.isFinite() } &&
                                swipe(sx, sy, ex, ey, duration)
                            results.add(if (ok) "Swipe dispatched." else "Swipe rejected or failed.")
                        }
                        "tap_control" -> {
                            val label = action.optString("label")
                            val expectedPackage = observedPackage
                            val tapped = !expectedPackage.isNullOrBlank() &&
                                clickVisibleText(label, expectedPackage)
                            results.add(
                                if (tapped) "Accessibility accepted a tap on $label."
                                else "Tap rejected: the observed foreground app changed or could not be verified."
                            )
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
                                if (!isAutomationCurrent(generation)) return@post
                                visionBusy = false
                                startChatGptTask(prompt, generation = generation)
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
                    .joinToString("\n\n").ifBlank { "I'm not sure what action to take." }
                mainHandler.post {
                    if (!isAutomationCurrent(generation)) return@post
                    visionBusy = false
                    panelResult?.text = answer.take(10000)
                }
            } catch (error: Exception) {
                mainHandler.post {
                    if (!isAutomationCurrent(generation)) return@post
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
    private fun findInstalledAppByLabel(label: String): android.content.pm.ApplicationInfo? {
        if (label.isBlank()) return null
        val wanted = when (label.trim().lowercase()) {
            "gpt", "chat gpt", "openai" -> "chatgpt"
            "google ai", "gemini ai" -> "gemini"
            else -> label.trim().lowercase()
        }
        val installed = packageManager.getInstalledApplications(0)
        val exactMatches = installed.filter {
            packageManager.getApplicationLabel(it).toString().equals(wanted, ignoreCase = true)
        }
        if (exactMatches.size == 1) return exactMatches.single()
        if (exactMatches.size > 1) return null
        val partialMatches = installed.filter {
            packageManager.getApplicationLabel(it).toString().contains(wanted, ignoreCase = true)
        }
        return partialMatches.singleOrNull()
    }

    /** Resolve an installed app label to the package used by fresh screen observations. */
    fun installedAppPackageForLabel(label: String): String? =
        findInstalledAppByLabel(label)?.packageName

    /** Verify an app really became the foreground application before planning its next action. */
    fun isAppInForeground(label: String): Boolean {
        val expected = findInstalledAppByLabel(label)?.packageName ?: return false
        return currentForegroundApplicationPackageName() == expected
    }

    fun openAppByLabel(label: String): Boolean {
        val app = findInstalledAppByLabel(label) ?: return false
        val launch = packageManager.getLaunchIntentForPackage(app.packageName) ?: return false
        val previousTarget = lastExternalPackageName
        return try {
            // Remember the requested workspace before Android emits its focus event.
            // This avoids returning to a stale app between launch and observation.
            if (shouldRememberExternalPackage(app.packageName, packageName, knownAssistantPackages)) {
                lastExternalPackageName = app.packageName
            }
            launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            startActivity(launch)
            true
        } catch (_: Exception) {
            lastExternalPackageName = previousTarget
            false
        }
    }

    private fun currentForegroundApplicationPackageName(): String? {
        // In split-screen, the first TYPE_APPLICATION window may belong to the inactive pane.
        // Prefer Android's active application window before falling back to any app root.
        val activeRoot = windows.firstOrNull {
            it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION && it.isActive
        }?.root
        val activePackage = try {
            activeRoot?.packageName?.toString()
        } finally {
            activeRoot?.recycle()
        }
        if (!activePackage.isNullOrBlank()) return activePackage

        val fallbackRoot = windows.firstOrNull {
            it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION
        }?.root ?: rootInActiveWindow ?: return null
        return try {
            selectForegroundApplicationPackage(
                activeApplicationPackage = activePackage,
                fallbackApplicationPackage = fallbackRoot.packageName?.toString()
            )
        } finally {
            fallbackRoot.recycle()
        }
    }

    /** Return to the app that was active before ZeroTap/ChatGPT handled the task. */
    fun returnToLastExternalApp(): Boolean {
        val target = lastExternalPackageName ?: return false
        if (!shouldRememberExternalPackage(target, packageName, knownAssistantPackages)) {
            lastExternalPackageName = null
            return false
        }
        // The requested app may already be foreground. Don't relaunch it before
        // every observation; doing so can bounce the editor back to its launcher.
        if (currentForegroundApplicationPackageName() == target) return false
        val launch = packageManager.getLaunchIntentForPackage(target) ?: return false
        return try {
            launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            startActivity(launch)
            true
        } catch (_: Exception) {
            false
        }
    }

    fun delegateToChatGpt(prompt: String, onComplete: ((String) -> Unit)? = null) {
        delegateToChatGpt(prompt, startNewConversation = false, onComplete = onComplete)
    }

    fun delegateToChatGpt(
        prompt: String,
        startNewConversation: Boolean,
        onComplete: ((String) -> Unit)? = null
    ) {
        val foregroundPackage = currentForegroundApplicationPackageName()
        val capturedPackage = pendingBlenderScreenshotPackageName
        val screenshotJpeg = pendingBlenderScreenshotJpeg?.takeIf { jpeg ->
            isBlenderPackage(foregroundPackage) &&
                isBlenderPackage(capturedPackage) &&
                BlenderScreenshotHandoff.isFreshForSameForegroundApp(
                    capturedPackageName = capturedPackage,
                    foregroundPackageName = foregroundPackage,
                    capturedAtMillis = pendingBlenderScreenshotCapturedAtMillis,
                    nowMillis = System.currentTimeMillis(),
                    imageSizeBytes = jpeg.size
                )
        }
        clearPendingBlenderScreenshot()
        if (screenshotJpeg != null && !foregroundPackage.isNullOrBlank()) {
            // The observed Blender app, not a previously remembered unrelated app, is the handoff source.
            lastExternalPackageName = foregroundPackage
        }
        delegateToAssistant("ChatGPT", prompt, onComplete, screenshotJpeg, startNewConversation)
    }

    fun delegateToGemini(prompt: String, onComplete: ((String) -> Unit)? = null) {
        delegateToAssistant("Gemini", prompt, onComplete)
    }

    private fun delegateToAssistant(
        appLabel: String,
        prompt: String,
        onComplete: ((String) -> Unit)? = null,
        screenshotJpeg: ByteArray? = null,
        startNewConversation: Boolean = false
    ) {
        val generation = automationGate.currentGeneration()
        mainHandler.post {
            if (!isAutomationCurrent(generation)) return@post
            if (startNewConversation) {
                // MainActivity already captured and supplied the fresh app observation.
                // Do not reopen the previous target or append a new task to an old GPT thread.
                if (startNewConversation && screenshotJpeg != null) {
                    postActivity("Keeping the ChatGPT image-share composer; verifying its fresh blank conversation without clicking New chat or discarding the attachment.")
                }
                startAssistantTask(
                    appLabel, prompt, onComplete, generation, screenshotJpeg,
                    startNewConversation = startNewConversation
                )
                return@post
            }
            val previousPackage = lastExternalPackageName?.takeIf {
                shouldRememberExternalPackage(it, packageName, knownAssistantPackages)
            }
            val previousLaunch = previousPackage?.let { packageManager.getLaunchIntentForPackage(it) }
            if (previousPackage != null && previousLaunch != null) {
                try {
                    previousLaunch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                    startActivity(previousLaunch)
                    mainHandler.postDelayed({
                        if (isAutomationCurrent(generation)) {
                            if (screenshotJpeg != null && appLabel.equals("ChatGPT", ignoreCase = true)) {
                                startAssistantTask(appLabel, prompt, onComplete, generation, screenshotJpeg)
                            } else {
                                analyseScreenThenAskAssistant(appLabel, prompt, onComplete, generation)
                            }
                        }
                    }, 1200)
                } catch (error: Exception) {
                    reportHandoffFailure(
                        "Could not return to the app you were using: ${error.localizedMessage ?: "unknown error"}.",
                        onComplete,
                        generation
                    )
                }
            } else {
                // The current task may already contain an observation from ZeroTap.
                // Do not block GPT/Gemini handoff just because there is no safe
                // previously remembered app to reopen.
                startAssistantTask(appLabel, prompt, onComplete, generation, screenshotJpeg)
            }
        }
    }
    private fun reportHandoffFailure(
        message: String,
        onComplete: ((String) -> Unit)? = null,
        generation: Long = automationGate.currentGeneration()
    ) {
        if (!isAutomationCurrent(generation)) return
        visionBusy = false
        val diagnostic = "ZEROTAP_ERROR: $message"
        if (onComplete != null) {
            onComplete(diagnostic)
        } else {
            if (panel == null) {
                showFloatingAssistant()
                showPanel()
            }
            panelResult?.text = diagnostic
        }
    }

    private fun startChatGptTask(
        prompt: String,
        onComplete: ((String) -> Unit)? = null,
        generation: Long = automationGate.currentGeneration()
    ) {
        startAssistantTask("ChatGPT", prompt, onComplete, generation)
    }

    private fun startAssistantTask(
        appLabel: String,
        prompt: String,
        onComplete: ((String) -> Unit)? = null,
        generation: Long = automationGate.currentGeneration(),
        screenshotJpeg: ByteArray? = null,
        startNewConversation: Boolean = false
    ) {
        var actionSendExtraText: String? = null
        if (!isAutomationCurrent(generation)) return
        if (chatGptActive) {
            reportHandoffFailure("A request is already running in $appLabel.", onComplete, generation)
            return
        }
        val app = packageManager.getInstalledApplications(0).firstOrNull {
            packageManager.getApplicationLabel(it).toString().contains(appLabel, true)
        }
        val launch = app?.let { packageManager.getLaunchIntentForPackage(it.packageName) }
        if (app == null || launch == null) {
            reportHandoffFailure("$appLabel is not installed or Android cannot launch it.", onComplete, generation)
            return
        }

        chatGptActive = true
        chatGptNewChatClicked = false
        chatGptBlankChatVerificationAttempts = 0
        chatGptLastBlankChatBlockReason = ""
        chatGptWelcomeOcrInFlight = false
        chatGptSessionGeneration = generation
        chatGptPackageName = app.packageName
        knownAssistantPackages.add(app.packageName)
        clearChatGptSharedScreenshot()
        val screenshotWasRequested = screenshotJpeg != null && appLabel.equals("ChatGPT", ignoreCase = true)
        val sharedScreenshot = if (screenshotWasRequested) {
            prepareScreenshotForChatGpt(app.packageName, screenshotJpeg!!)
        } else null
        chatGptImageNotAttached = screenshotWasRequested && sharedScreenshot == null
        chatGptPrompt = compactPlannerText(
            if (sharedScreenshot != null) promptForAttachedScreenshot(prompt) else prompt,
            20000
        )
        chatGptImageHandoffPending = sharedScreenshot != null
        chatGptImageTextFallbackUsed = false
        chatGptTextOnlyFallbackPrompt = ""
        chatGptResultCallback = onComplete
        chatGptStartedAt = System.currentTimeMillis()
        chatGptLastSnapshot = ""
        chatGptStablePolls = 0
        chatGptPolls = 0
        chatGptAwaitingSubmission = false
        chatGptSubmissionChecks = 0
        chatGptSendAttempts = 0
        chatGptSendActionAccepted = false
        chatGptUserMessageVisible = false
        chatGptSubmissionVerified = false
        chatGptReplyPages.clear()
        chatGptReplyScrollAttempts = 0
        chatGptReplyReading = false
        chatGptReplyLastPage = null
        chatGptReplyRepeatedPages = 0
        chatGptReplyPromptAnchor = ""
        chatGptReplyPromptStartAnchor = ""
        chatGptPromptExpandAttempts = 0
        chatGptPromptExpansionLogged = false
        chatGptPromptBoundaryMissingSinceMs = 0L
        chatGptReplyRootRetries = 0

        panel?.let { safeRemoveView(it) }
        panel = null
        panelLayoutParams = null
        panelResult = null
        panelActivityLog = null
        panelRunSummary = null
        typeInput = null
        tapInput = null
        bubble?.let { safeRemoveView(it) }
        bubble = null
        bubbleStatus = null
        bubbleStop = null
        // Keep a red emergency-stop chip visible over ChatGPT/Gemini while the handoff runs.
        showFloatingAssistant()

        try {
            if (sharedScreenshot != null) {
                try {
                    val shareIntent = BlenderScreenshotHandoff.createShareIntent(
                        chatGptPackageName = app.packageName,
                        imageUri = sharedScreenshot.uri,
                        prompt = chatGptPrompt
                    )
                    // ACTION_SEND carries the reference description/contact-sheet guidance.
                    // Type the same effective text into the composer instead of replacing it
                    // with the pre-contact-sheet prompt.
                    val effectiveSharePrompt = shareIntent.getStringExtra(Intent.EXTRA_TEXT)
                    actionSendExtraText = shareIntent.getStringExtra(Intent.EXTRA_TEXT)
                    if (!effectiveSharePrompt.isNullOrBlank()) {
                        chatGptPrompt = compactPlannerText(effectiveSharePrompt, 20000)
                        chatGptTextOnlyFallbackPrompt = compactPlannerText(
                            ChatGptImageLimitFallback.buildTextOnlyFallbackPrompt(effectiveSharePrompt),
                            20000
                        )
                    }
                    startActivity(shareIntent)
                    postActivity("Blender screenshot share intent opened in ChatGPT; image receipt still needs visual confirmation.")
                } catch (_: Exception) {
                    // Fall back without claiming an image was attached.
                    clearChatGptSharedScreenshot()
                    chatGptImageHandoffPending = false
                    chatGptImageNotAttached = true
                    chatGptPrompt = compactPlannerText(
                        chatGptTextOnlyFallbackPrompt.ifBlank { prompt },
                        20000
                    )
                    launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                    startActivity(launch)
                    postActivity("ChatGPT image sharing was unavailable; continuing with text-only screen evidence.")
                }
            } else {
                launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                startActivity(launch)
            }
            mainHandler.postDelayed({
                if (isAutomationCurrent(generation) && chatGptActive &&
                    chatGptSessionGeneration == generation
                ) {
                    val promptUuid = UUID.randomUUID().toString()
                    val promptBoundary = buildChatGptPromptBoundary(chatGptPrompt, promptUuid)
                    chatGptPrompt = promptBoundary.prompt
                    chatGptPromptUuid = promptUuid
                    chatGptReplyPromptAnchor = promptBoundary.anchor
                    chatGptReplyPromptStartAnchor = promptBoundary.startAnchor
                    chatGptShareExtraText = actionSendExtraText
                    chatGptLaunchPath = when {
                        chatGptImageHandoffPending -> LaunchPath.IMAGE_SHARE
                        startNewConversation -> LaunchPath.NORMAL_NEW_CHAT
                        else -> LaunchPath.FOLLOW_UP_RETRY
                    }
                    chatGptComposerCheckCounter = 0
                    chatGptPromptExpandAttempted = false
                    chatGptPromptExpandVerified = false
                    chatGptPromptExpandPendingVerification = false
                    val contracts = if (chatGptPrompt.contains("APP-ONLY TASK:", ignoreCase = true)) {
                        listOf("DEVICE_ACTION_JSON", "REPORT_JSON")
                    } else {
                        listOf("DEVICE_ACTION", "READ", "FILE", "REPORT")
                    }
                    runCatching {
                        (application as? ZeroTapDiagnosticsApplication)?.diagnosticLoggerV2?.logPromptPrepared(
                            uuid = promptUuid,
                            fullPrompt = chatGptPrompt,
                            allowedContracts = contracts,
                            saveExportAllowed = false,
                            intentAction = if (chatGptImageHandoffPending) Intent.ACTION_SEND else null,
                            extraText = chatGptShareExtraText
                        )
                    }
                    if (startNewConversation) {
                        prepareNewChatGptConversation(
                            attempt = 0,
                            generation = generation,
                            allowNewChatButton = !chatGptImageHandoffPending
                        )
                    } else {
                        enterChatGptPrompt(0, generation)
                    }
                }
            }, 1800)
        } catch (error: Exception) {
            clearChatGptSharedScreenshot()
            finishChatGptTask(
                "ZEROTAP_ERROR: Couldn't open $appLabel: ${error.localizedMessage ?: "unknown error"}",
                generation
            )
        }
    }
    // Screenshots are analysed entirely on-device. ChatGPT receives only text.
    private fun analyseScreenThenAskChatGpt(
        prompt: String,
        onComplete: ((String) -> Unit)? = null,
        generation: Long = automationGate.currentGeneration()
    ) {
        analyseScreenThenAskAssistant("ChatGPT", prompt, onComplete, generation)
    }

    /**
     * Creates a privacy-conscious text-only description when a screenshot cannot
     * be analysed locally. No image or file is attached to the ChatGPT handoff.
     */
    private fun buildTextOnlyScreenReport(reason: String): String {
        val visibleText = readVisibleText()
        if (visibleText.startsWith("SAFETY_BLOCKED:")) return visibleText
        val controls = describeInteractiveControls()
        if (controls.startsWith("SAFETY_BLOCKED:")) return controls
        val foreground = currentForegroundApplicationPackageName() ?: "Unknown foreground application"
        return buildString {
            append("TEXT-ONLY SCREEN REPORT (no screenshot, image, or file attached).\n")
            append("Foreground application: ").append(foreground).append("\n")
            append("Why visual analysis was unavailable: ").append(reason.take(500)).append("\n\n")
            append("ACCESSIBLE ON-SCREEN TEXT:\n")
            append(visibleText.take(7000)).append("\n\n")
            append("VISIBLE INTERACTIVE CONTROLS AND SCREEN-PIXEL BOUNDS:\n")
            append(controls.take(6000)).append("\n\n")
            append("LIMITATIONS: This is an accessibility-tree description, not a visual screenshot. ")
            append("Canvas-rendered Godot content, icons, colours, 3D models, and unlabeled controls may not be exposed. ")
            append("Do not infer unseen visual details. Ask ZeroTap to capture a new screenshot or provide more evidence if needed.")
        }
    }

    private fun handoffWithTextOnlyScreenReport(
        appLabel: String,
        prompt: String,
        reason: String,
        onComplete: ((String) -> Unit)?,
        generation: Long
    ) {
        if (!isAutomationCurrent(generation)) return
        val report = buildTextOnlyScreenReport(reason)
        if (report.startsWith("SAFETY_BLOCKED:")) {
            reportHandoffFailure("Screen description was blocked by ZeroTap's purchase/payment safety policy. No screen content was sent.", onComplete, generation)
            return
        }
        startAssistantTask(
            appLabel,
            "$prompt\n\n$report",
            onComplete,
            generation
        )
    }

    private fun analyseScreenThenAskAssistant(
        appLabel: String,
        prompt: String,
        onComplete: ((String) -> Unit)? = null,
        generation: Long = automationGate.currentGeneration()
    ) {
        if (!isAutomationCurrent(generation)) return
        val model = LocalLanguageModel.active
        if (model == null && VisionPsy2Model.active == null && TurboVisionModel.active == null) {
            handoffWithTextOnlyScreenReport(appLabel, prompt, "No local vision model is loaded.", onComplete, generation)
            return
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            handoffWithTextOnlyScreenReport(appLabel, prompt, "This Android version does not support ZeroTap's screenshot-analysis path.", onComplete, generation)
            return
        }
        if (visionBusy) {
            reportHandoffFailure("Another screen-analysis task is already running. Wait for it to finish.", onComplete, generation)
            return
        }

        visionBusy = true
        panelResult?.text = "ZeroTap is analysing your screen privately…"
        val panelView = panel
        val savedParams = panelLayoutParams
        if (panelView != null) safeRemoveView(panelView)

        requestScreenCapture(object : TakeScreenshotCallback {
            override fun onSuccess(screenshot: ScreenshotResult) {
                if (!isAutomationCurrent(generation)) {
                    screenshot.hardwareBuffer.close()
                    return
                }
                var source: Bitmap? = null
                try {
                    val hardware = Bitmap.wrapHardwareBuffer(screenshot.hardwareBuffer, screenshot.colorSpace)
                    try {
                        source = hardware?.copy(Bitmap.Config.ARGB_8888, false)
                    } finally {
                        hardware?.recycle()
                        screenshot.hardwareBuffer.close()
                    }
                    restorePanelAfterCapture(panelView, savedParams)
                    if (panelView == null) showFloatingAssistant()
                    val bitmap = source ?: throw IllegalStateException("Could not prepare the screenshot.")
                    val scale = minOf(1f, 1600f / maxOf(bitmap.width, bitmap.height).toFloat())
                    val prepared = if (scale < 1f) {
                        Bitmap.createScaledBitmap(
                            bitmap,
                            (bitmap.width * scale).toInt().coerceAtLeast(1),
                            (bitmap.height * scale).toInt().coerceAtLeast(1),
                            true
                        )
                    } else bitmap
                    if (prepared !== bitmap) bitmap.recycle()

                    val imageBytes = ByteArrayOutputStream().use { output ->
                        if (!prepared.compress(Bitmap.CompressFormat.JPEG, 86, output)) {
                            throw IllegalStateException("Could not encode the screenshot.")
                        }
                        output.toByteArray()
                    }
                    prepared.recycle()

                    visionExecutor.execute {
                        try {
                            if (!isAutomationCurrent(generation)) return@execute
                            if (!isAutomationCurrent(generation)) return@execute
                            val description = describeScreenWithFallback(
                                visionPsy2Describe = VisionPsy2Model.active?.let { visionPsy2 ->
                                    { visionPsy2.describeScreen(imageBytes) { isAutomationCurrent(generation) } }
                                },
                                turboDescribe = TurboVisionModel.active?.let { fastVision ->
                                    { fastVision.describeScreen(imageBytes) }
                                },
                                gemmaDescribe = model?.let { gemma ->
                                    { gemma.describeImage(imageBytes, "You are ZeroTap's private on-device screen reader. Describe the visible app, important text, controls, errors, editor state and task context accurately. Do not guess.") }
                                }
                            ).description
                            if (!isAutomationCurrent(generation)) return@execute
                            mainHandler.post {
                                if (!isAutomationCurrent(generation)) return@post
                                visionBusy = false
                                startAssistantTask(
                                    appLabel,
                                    "$prompt\n\nSCREEN ANALYSIS BY ZEROTAP (processed locally; screenshot not sent):\n$description",
                                    onComplete,
                                    generation
                                )
                            }
                        } catch (error: Exception) {
                            mainHandler.post {
                                if (!isAutomationCurrent(generation)) return@post
                                handoffWithTextOnlyScreenReport(
                                    appLabel,
                                    prompt,
                                    "Local screen understanding failed: ${error.localizedMessage ?: "unknown error"}.",
                                    onComplete,
                                    generation
                                )
                            }
                        }
                    }
                } catch (error: Exception) {
                    source?.recycle()
                    restorePanelAfterCapture(panelView, savedParams)
                    if (panelView == null) showFloatingAssistant()
                    if (isAutomationCurrent(generation)) {
                        handoffWithTextOnlyScreenReport(
                            appLabel,
                            prompt,
                            "Android screenshot preparation failed: ${error.localizedMessage ?: "unknown error"}.",
                            onComplete,
                            generation
                        )
                    }
                }
            }

            override fun onFailure(errorCode: Int) {
                if (!isAutomationCurrent(generation)) return
                restorePanelAfterCapture(panelView, savedParams)
                if (panelView == null) showFloatingAssistant()
                handoffWithTextOnlyScreenReport(
                    appLabel,
                    prompt,
                    "Android screenshot capture failed (error $errorCode).",
                    onComplete,
                    generation
                )
            }
        })
    }

    private fun chatGptRoot(): AccessibilityNodeInfo? {
        // Prefer the active/focused ChatGPT application window. Android can expose
        // stale or inactive application roots before the visible split-screen pane.
        val applicationWindows = windows
            .filter { it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION }
            .sortedByDescending { chatGptWindowPriority(it.isActive, it.isFocused) }
        for (window in applicationWindows) {
            val candidate = window.root ?: continue
            if (candidate.packageName?.toString() == chatGptPackageName) return candidate
            candidate.recycle()
        }

        val activeRoot = rootInActiveWindow ?: return null
        return if (activeRoot.packageName?.toString() == chatGptPackageName) {
            activeRoot
        } else {
            activeRoot.recycle()
            null
        }
    }

    /**
     * Pick the ChatGPT composer, not an unrelated editable control such as search.
     * The returned node is an owned copy; the caller must recycle it.
     */
    private fun findEditableNode(
        node: AccessibilityNodeInfo?,
        assistantMessageSubmission: Boolean = false
    ): AccessibilityNodeInfo? {
        if (node == null || isRestrictedScreenOrAction(node, assistantMessageSubmission = assistantMessageSubmission)) return null
        var best: AccessibilityNodeInfo? = null
        var bestScore = Int.MIN_VALUE

        fun visit(current: AccessibilityNodeInfo?) {
            if (current == null) return
            if (current.isEditable && current.isEnabled && current.isVisibleToUser) {
                val label = listOf(
                    current.text?.toString().orEmpty(),
                    current.hintText?.toString().orEmpty(),
                    current.contentDescription?.toString().orEmpty(),
                    current.viewIdResourceName.orEmpty()
                ).joinToString(" ").lowercase()
                val fieldIdentity = listOf(
                    current.hintText?.toString().orEmpty(),
                    current.contentDescription?.toString().orEmpty(),
                    current.viewIdResourceName.orEmpty()
                ).joinToString(" ").lowercase()
                if (ZeroTapSafetyPolicy.isRestrictedField(fieldIdentity)) return
                var score = 0
                if (label.contains("message") || label.contains("ask anything") ||
                    label.contains("chatgpt") || label.contains("gemini") ||
                    label.contains("prompt") || label.contains("reply") ||
                    label.contains("enter a prompt")) score += 20
                if (current.isFocused) score += 8
                if (label.contains("search") || label.contains("find in chat") ||
                    label.contains("rename")) score -= 40
                if (current.text.isNullOrEmpty()) score += 1

                if (score > bestScore) {
                    best?.recycle()
                    best = AccessibilityNodeInfo.obtain(current)
                    bestScore = score
                }
            }
            for (index in 0 until current.childCount) {
                val child = current.getChild(index) ?: continue
                visit(child)
                child.recycle()
            }
        }

        visit(node)
        return best
    }

    private fun findChatGptSendNode(node: AccessibilityNodeInfo?): AccessibilityNodeInfo? {
        if (node == null) return null
        val text = node.text?.toString().orEmpty().trim()
        val description = node.contentDescription?.toString().orEmpty().trim()
        val resource = node.viewIdResourceName.orEmpty()
        val hasSendLabel = listOf(text, description).any { value ->
            value.equals("send", true) || value.equals("send prompt", true) ||
                value.equals("send message", true) ||
                value.contains("send message", true) || value.contains("send prompt", true)
        } || resource.contains("send", ignoreCase = true)
        if (hasSendLabel && node.isEnabled && node.isVisibleToUser) {
            if (node.isClickable || node.actionList.any { it.id == AccessibilityNodeInfo.ACTION_CLICK }) {
                return AccessibilityNodeInfo.obtain(node)
            }
            var parent = node.parent
            while (parent != null) {
                val next = parent.parent
                if (parent.isClickable && parent.isEnabled && parent.isVisibleToUser) return parent
                parent.recycle()
                parent = next
            }
            return AccessibilityNodeInfo.obtain(node)
        }
        for (index in 0 until node.childCount) {
            val child = node.getChild(index) ?: continue
            val found = findChatGptSendNode(child)
            child.recycle()
            if (found != null) return found
        }
        return null
    }

    /** Finds an unlabeled clickable Send sibling to the right of the populated composer. */
    private fun findChatGptSendSibling(
        root: AccessibilityNodeInfo,
        assistantMessageSubmission: Boolean = false
    ): AccessibilityNodeInfo? {
        val editor = findEditableNode(root, assistantMessageSubmission = assistantMessageSubmission) ?: return null
        if (editor.text.isNullOrBlank()) {
            editor.recycle()
            return null
        }
        val parent = editor.parent
        val editorBounds = Rect()
        editor.getBoundsInScreen(editorBounds)
        editor.recycle()
        if (parent == null) return null
        try {
            var best: AccessibilityNodeInfo? = null
            var bestDistance = Int.MAX_VALUE
            for (index in 0 until parent.childCount) {
                val sibling = parent.getChild(index) ?: continue
                try {
                    if (!sibling.isClickable || !sibling.isEnabled || !sibling.isVisibleToUser) continue
                    val bounds = Rect()
                    sibling.getBoundsInScreen(bounds)
                    if (bounds.isEmpty || bounds.centerX() <= editorBounds.centerX()) continue
                    val verticalOverlap = minOf(bounds.bottom, editorBounds.bottom) - maxOf(bounds.top, editorBounds.top)
                    if (verticalOverlap <= 0) continue
                    val distance = bounds.centerX() - editorBounds.centerX()
                    if (distance < bestDistance) {
                        best?.recycle()
                        best = AccessibilityNodeInfo.obtain(sibling)
                        bestDistance = distance
                    }
                } finally {
                    sibling.recycle()
                }
            }
            return best
        } finally {
            parent.recycle()
        }
    }

    private fun collectChatGptLines(root: AccessibilityNodeInfo?): Set<String> {
        val lines = linkedSetOf<String>()
        var visited = 0
        fun collect(node: AccessibilityNodeInfo?) {
            if (node == null || lines.size >= 500 || visited++ >= MAX_CHATGPT_ACCESSIBILITY_TREE_NODES) return
            // Exclude the entire editable subtree: its text and descriptions are
            // composer data, never assistant output or a reply-boundary source.
            if (node.isEditable) return
            if (node.isVisibleToUser) {
                node.text?.toString()?.trim()?.takeIf { it.isNotEmpty() }?.let { lines.add(it) }
                node.contentDescription?.toString()?.trim()?.takeIf { it.isNotEmpty() }?.let { lines.add(it) }
            }
            for (index in 0 until node.childCount) {
                val child = node.getChild(index) ?: continue
                collect(child)
                child.recycle()
                if (lines.size >= 500 || visited >= MAX_CHATGPT_ACCESSIBILITY_TREE_NODES) break
            }
        }
        collect(root)
        return lines
    }

    private fun findImeActionNode(node: AccessibilityNodeInfo?): AccessibilityNodeInfo? {
        if (node == null) return null
        val label = listOf(
            node.text?.toString().orEmpty(),
            node.contentDescription?.toString().orEmpty(),
            node.viewIdResourceName.orEmpty()
        ).joinToString(" ").trim().lowercase()
        val isImeAction = label.contains("send") || label.contains("enter") ||
            label.contains("action key") || label == "go" || label == "done"
        if (isImeAction && node.isEnabled && node.isVisibleToUser) {
            if (node.isClickable || node.actionList.any { it.id == AccessibilityNodeInfo.ACTION_CLICK }) {
                return AccessibilityNodeInfo.obtain(node)
            }
            var parent = node.parent
            while (parent != null) {
                val next = parent.parent
                if (parent.isClickable && parent.isEnabled && parent.isVisibleToUser) return parent
                parent.recycle()
                parent = next
            }
            return AccessibilityNodeInfo.obtain(node)
        }
        for (index in 0 until node.childCount) {
            val child = node.getChild(index) ?: continue
            val found = findImeActionNode(child)
            child.recycle()
            if (found != null) return found
        }
        return null
    }

    private fun findImeActionButton(): AccessibilityNodeInfo? {
        val inputMethodWindow = windows.firstOrNull {
            it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_INPUT_METHOD
        } ?: return null
        val root = inputMethodWindow.root ?: return null
        return try {
            findImeActionNode(root)
        } finally {
            root.recycle()
        }
    }

    private fun tapNodeCenter(node: AccessibilityNodeInfo): Boolean {
        if (isForegroundScreenRestricted()) return false
        val bounds = Rect()
        node.getBoundsInScreen(bounds)
        if (bounds.isEmpty || bounds.width() < 2 || bounds.height() < 2) return false
        val centerX = bounds.exactCenterX()
        val centerY = bounds.exactCenterY()
        val path = Path().apply {
            moveTo(centerX, centerY)
            lineTo(centerX + 1f, centerY + 1f)
        }
        val gesture = GestureDescription.Builder()
            .addStroke(GestureDescription.StrokeDescription(path, 0, 90))
            .build()
        return dispatchGesture(gesture, null, null)
    }

    private fun findChatGptControlNode(
        node: AccessibilityNodeInfo?,
        matches: (String?, String?, String?) -> Boolean
    ): AccessibilityNodeInfo? {
        var visited = 0
        fun visit(current: AccessibilityNodeInfo?): AccessibilityNodeInfo? {
            if (current == null || visited++ >= MAX_CHATGPT_ACCESSIBILITY_TREE_NODES) return null
            val text = current.text?.toString()
            val description = current.contentDescription?.toString()
            val resource = current.viewIdResourceName
            if (matches(text, description, resource) && current.isEnabled && current.isVisibleToUser) {
                if (current.isClickable || current.actionList.any { it.id == AccessibilityNodeInfo.ACTION_CLICK }) {
                    return AccessibilityNodeInfo.obtain(current)
                }
                var parent = current.parent
                var depth = 0
                while (parent != null && depth++ < 4) {
                    val next = parent.parent
                    if (parent.isClickable && parent.isEnabled && parent.isVisibleToUser) {
                        next?.recycle()
                        return parent
                    }
                    parent.recycle()
                    parent = next
                }
            }
            for (index in 0 until current.childCount) {
                val child = current.getChild(index) ?: continue
                val found = visit(child)
                child.recycle()
                if (found != null) return found
                if (visited >= MAX_CHATGPT_ACCESSIBILITY_TREE_NODES) break
            }
            return null
        }
        return visit(node)
    }

    private fun findChatGptAnchorNode(node: AccessibilityNodeInfo?, anchor: String): AccessibilityNodeInfo? {
        if (node == null || anchor.isBlank()) return null
        val normalisedAnchor = normaliseChatGptAnchor(anchor)
        var visited = 0
        fun visit(current: AccessibilityNodeInfo?): AccessibilityNodeInfo? {
            if (current == null || visited++ >= MAX_CHATGPT_ACCESSIBILITY_TREE_NODES) return null
            val nodeText = listOf(
                current.text?.toString().orEmpty(),
                current.contentDescription?.toString().orEmpty()
            ).joinToString(" ")
            if (normaliseChatGptAnchor(nodeText).contains(normalisedAnchor)) {
                return AccessibilityNodeInfo.obtain(current)
            }
            for (index in 0 until current.childCount) {
                val child = current.getChild(index) ?: continue
                val found = visit(child)
                child.recycle()
                if (found != null) return found
                if (visited >= MAX_CHATGPT_ACCESSIBILITY_TREE_NODES) break
            }
            return null
        }
        return visit(node)
    }

    private fun findChatGptPromptExpandNode(
        root: AccessibilityNodeInfo,
        promptStartAnchor: String
    ): AccessibilityNodeInfo? {
        var container = findChatGptAnchorNode(root, promptStartAnchor) ?: return null
        try {
            repeat(10) {
                val expand = findChatGptControlNode(container, ::isChatGptExpandPromptControl)
                if (expand != null) return expand
                val parent = container.parent ?: return null
                container.recycle()
                container = parent
            }
            return null
        } finally {
            container.recycle()
        }
    }

    private fun prepareNewChatGptConversation(
        attempt: Int,
        generation: Long,
        allowNewChatButton: Boolean = true
    ) {
        if (!chatGptActive || chatGptSessionGeneration != generation || !isAutomationCurrent(generation)) return
        chatGptBlankChatVerificationAttempts = attempt + 1
        val root = chatGptRoot()
        if (root == null) {
            chatGptLastBlankChatBlockReason = "ChatGPT's application window is not currently accessible."
            runCatching {
                (application as? ZeroTapDiagnosticsApplication)?.diagnosticLoggerV2?.logComposerCheck(
                    checkNumber = ++chatGptComposerCheckCounter,
                    launchPath = if (chatGptImageHandoffPending) LaunchPath.IMAGE_SHARE else chatGptLaunchPath,
                    welcomeCards = 0,
                    editable = false,
                    composerText = "",
                    expectedPromptUuid = chatGptPromptUuid,
                    expectedPromptLength = chatGptPrompt.length,
                    verdict = "BLOCKED_ROOT_UNAVAILABLE",
                    reason = chatGptLastBlankChatBlockReason
                )
            }
            if (!shouldRetryChatGptNewChatVerification(attempt)) {
                val reason = chatGptLastBlankChatBlockReason
                postActivity("ChatGPT new-chat verification stopped after $chatGptBlankChatVerificationAttempts checks: $reason")
                finishChatGptTask(
                    "ZEROTAP_ERROR: ChatGPT did not expose a verifiable application window after $chatGptBlankChatVerificationAttempts checks. Last blocker: $reason No task prompt was submitted.",
                    generation
                )
            } else {
                if (attempt in setOf(0, 1, 5, 10, 15, 20, 25)) {
                    postActivity("ChatGPT new-chat verification is waiting for its application window (check $chatGptBlankChatVerificationAttempts/$CHATGPT_NEW_CHAT_VERIFY_MAX_ATTEMPTS).")
                }
                mainHandler.postDelayed({ prepareNewChatGptConversation(attempt + 1, generation, allowNewChatButton) }, CHATGPT_NEW_CHAT_VERIFY_RETRY_DELAY_MS)
            }
            return
        }
        if (isRestrictedScreenOrAction(root, assistantMessageSubmission = true)) {
            root.recycle()
            finishChatGptTask(
                "ZEROTAP_SAFETY_BLOCKED: ChatGPT showed a checkout or payment-entry screen. No new conversation was opened and no task prompt was submitted.",
                generation
            )
            return
        }
        fun verifiedBlankComposer(): Boolean {
            val composer = findEditableNode(root, assistantMessageSubmission = true)
            val composerText = composer?.text?.toString()
            val identity = listOf(
                composer?.hintText?.toString().orEmpty(),
                composer?.contentDescription?.toString().orEmpty(),
                composer?.viewIdResourceName.orEmpty()
            ).joinToString(" ")
            val visibleLines = collectChatGptLines(root)
            val composerAvailable = composer?.let { it.isEnabled && it.isVisibleToUser } == true
            val editable = composer?.isEditable == true && composerAvailable
            val blockReason = chatGptBlankConversationBlockReason(
                visibleLines = visibleLines,
                composerText = composerText,
                composerIdentity = identity,
                composerAvailable = composerAvailable,
                allowImageAttachmentMetadata = chatGptImageHandoffPending,
                allowExplicitNewChatTitle = chatGptNewChatClicked
            )
            runCatching {
                (application as? ZeroTapDiagnosticsApplication)?.diagnosticLoggerV2?.logComposerCheck(
                    checkNumber = ++chatGptComposerCheckCounter,
                    launchPath = if (chatGptImageHandoffPending) LaunchPath.IMAGE_SHARE else chatGptLaunchPath,
                    welcomeCards = countChatGptWelcomeSuggestionEvidence(visibleLines),
                    editable = editable,
                    composerText = composerText.orEmpty(),
                    expectedPromptUuid = chatGptPromptUuid,
                    expectedPromptLength = chatGptPrompt.length,
                    verdict = if (blockReason.isBlank()) "VERIFIED_BLANK" else "BLOCKED",
                    reason = blockReason.ifBlank { "Blank conversation verified by existing independent evidence." }
                )
            }
            composer?.recycle()
            chatGptLastBlankChatBlockReason = if (blockReason.isBlank()) {
                "Verified blank conversation: empty enabled composer and no unrecognised visible conversation text."
            } else {
                blockReason
            }
            if (blockReason.isNotBlank() && attempt in setOf(0, 1, 5, 10, 15, 20, 25)) {
                postActivity("ChatGPT blank-chat verification blocked (check ${attempt + 1}): " + blockReason.take(180))
            }
            return blockReason.isBlank()
        }
        if (verifiedBlankComposer()) {
            root.recycle()
            postActivity("Verified ChatGPT is already on a blank new-chat screen; no existing conversation will be reused.")
            enterChatGptPrompt(0, generation)
            return
        }
        if (!chatGptImageHandoffPending &&
            !chatGptWelcomeOcrInFlight &&
            shouldCaptureChatGptWelcomeOcr(attempt)
        ) {
            root.recycle()
            verifyChatGptBlankComposerWithOcr(attempt, generation)
            return
        }
        val newChat = if (chatGptNewChatClicked || !allowNewChatButton) null
            else findChatGptControlNode(root, ::isChatGptNewConversationControl)
        root.recycle()
        if (chatGptNewChatClicked || !allowNewChatButton) {
            if (!shouldRetryChatGptNewChatVerification(attempt)) {
                val reason = chatGptLastBlankChatBlockReason.ifBlank {
                    "ChatGPT did not expose a recognised blank-conversation state."
                }
                postActivity("ChatGPT new-chat verification stopped after $chatGptBlankChatVerificationAttempts checks. Last blocker: " + reason.take(180))
                finishChatGptTask(
                    if (chatGptNewChatClicked) {
                        "ZEROTAP_ERROR: ChatGPT's New chat selection did not produce a verifiable blank conversation after $chatGptBlankChatVerificationAttempts checks. Last blocker: $reason The existing thread was not reused and no task prompt was submitted."
                    } else {
                        "ZEROTAP_ERROR: ChatGPT's image-share screen did not expose a verifiable blank conversation after $chatGptBlankChatVerificationAttempts checks. Last blocker: $reason ZeroTap left the composer untouched and did not submit into an existing thread."
                    },
                    generation
                )
            } else {
                mainHandler.postDelayed({ prepareNewChatGptConversation(attempt + 1, generation, allowNewChatButton) }, CHATGPT_NEW_CHAT_VERIFY_RETRY_DELAY_MS)
            }
            return
        }
        if (newChat == null) {
            if (chatGptLastBlankChatBlockReason.isBlank()) {
                chatGptLastBlankChatBlockReason = "No recognised blank-conversation screen or accessible New chat control is visible."
            }
            if (!shouldRetryChatGptNewChatVerification(attempt)) {
                postActivity("ChatGPT exposed no safe new-chat target after $chatGptBlankChatVerificationAttempts checks.")
                finishChatGptTask(
                    "ZEROTAP_ERROR: ChatGPT exposed neither a verifiable blank new-chat screen nor an accessible New chat control after $chatGptBlankChatVerificationAttempts checks. The existing conversation was not reused; no task prompt was submitted.",
                    generation
                )
            } else {
                mainHandler.postDelayed({ prepareNewChatGptConversation(attempt + 1, generation, allowNewChatButton) }, CHATGPT_NEW_CHAT_VERIFY_RETRY_DELAY_MS)
            }
            return
        }
        val clicked = try {
            newChat.performAction(AccessibilityNodeInfo.ACTION_CLICK) || tapNodeCenter(newChat)
        } finally {
            newChat.recycle()
        }
        if (!clicked) {
            if (attempt >= 3) {
                finishChatGptTask(
                    "ZEROTAP_ERROR: ChatGPT exposed New chat, but Android did not accept the control. No task prompt was submitted.",
                    generation
                )
            } else {
                mainHandler.postDelayed({ prepareNewChatGptConversation(attempt + 1, generation, allowNewChatButton) }, 700)
            }
            return
        }
        chatGptNewChatClicked = true
        postActivity(
            if (allowNewChatButton) {
                "Selected ChatGPT's explicit New chat control; waiting for positive proof of a blank conversation before sending."
            } else {
                "Waiting for the image-share intent to expose a fresh blank ChatGPT composer; no prompt will be submitted to an existing thread."
            }
        )
        mainHandler.postDelayed({
            if (!chatGptActive || chatGptSessionGeneration != generation || !isAutomationCurrent(generation)) return@postDelayed
            prepareNewChatGptConversation(attempt + 1, generation, allowNewChatButton)
        }, CHATGPT_NEW_CHAT_VERIFY_RETRY_DELAY_MS)
    }

    /**
     * Re-checks the current ChatGPT window with local OCR when its Compose/accessibility
     * tree omits welcome-card labels. OCR evidence is combined with a fresh accessibility
     * root; the composer must still be enabled, editable and empty.
     */
    private fun verifyChatGptBlankComposerWithOcr(attempt: Int, generation: Long) {
        chatGptWelcomeOcrInFlight = true
        captureChatGptWelcomeOcr(generation) { ocrLines, errorCode, captureDetails ->
            if (!chatGptActive || chatGptSessionGeneration != generation || !isAutomationCurrent(generation)) {
                return@captureChatGptWelcomeOcr
            }
            chatGptWelcomeOcrInFlight = false
            if (errorCode == SCREEN_CAPTURE_BLOCK_PAYMENT) {
                finishChatGptTask(
                    "ZEROTAP_SAFETY_BLOCKED: A purchase or payment-entry screen was detected during ChatGPT verification. No message was sent and no control was tapped.",
                    generation
                )
                return@captureChatGptWelcomeOcr
            }

            var blockReason = "The fresh app-window OCR did not confirm a recognised new-chat welcome."
            var verified = false
            val root = chatGptRoot()
            if (root != null) {
                try {
                    if (isRestrictedScreenOrAction(root, assistantMessageSubmission = true)) {
                        finishChatGptTask(
                            "ZEROTAP_SAFETY_BLOCKED: ChatGPT showed a checkout or payment-entry screen. No new conversation was opened and no task prompt was submitted.",
                            generation
                        )
                        return@captureChatGptWelcomeOcr
                    }
                    val composer = findEditableNode(root, assistantMessageSubmission = true)
                    try {
                        val identity = listOf(
                            composer?.hintText?.toString().orEmpty(),
                            composer?.contentDescription?.toString().orEmpty(),
                            composer?.viewIdResourceName.orEmpty()
                        ).joinToString(" ")
                        val accessibilityLines = collectChatGptLines(root)
                        val composerText = composer?.text?.toString().orEmpty()
                        val composerAvailable = composer?.let { it.isEnabled && it.isVisibleToUser } == true
                        val composerEmpty = composerAvailable && composer?.text.isNullOrBlank()
                        val composerLabelRecognised = hasChatGptComposerIdentity(identity)
                        val welcomeSuggestionCount = countChatGptWelcomeSuggestionEvidence(ocrLines)
                        postActivity(
                            "ChatGPT new-chat evidence (content-free): " +
                                buildChatGptWelcomeOcrEvidenceSummary(
                                    attempt, accessibilityLines.size, ocrLines.size, welcomeSuggestionCount,
                                    composerAvailable, composerEmpty, composerLabelRecognised,
                                    chatGptNewChatClicked, errorCode, captureDetails
                                )
                        )
                        blockReason = chatGptBlankConversationBlockReason(
                            visibleLines = accessibilityLines + ocrLines,
                            composerText = composerText,
                            composerIdentity = identity,
                            composerAvailable = composerAvailable,
                            allowImageAttachmentMetadata = chatGptImageHandoffPending,
                            allowExplicitNewChatTitle = chatGptNewChatClicked,
                            allowVerifiedWelcomeSuggestions = welcomeSuggestionCount >= 2
                        )
                        verified = blockReason.isBlank()
                        runCatching {
                            (application as? ZeroTapDiagnosticsApplication)?.diagnosticLoggerV2?.logComposerCheck(
                                checkNumber = ++chatGptComposerCheckCounter,
                                launchPath = if (chatGptImageHandoffPending) LaunchPath.IMAGE_SHARE else chatGptLaunchPath,
                                welcomeCards = welcomeSuggestionCount,
                                editable = composer?.isEditable == true && composerAvailable,
                                composerText = composerText,
                                expectedPromptUuid = chatGptPromptUuid,
                                expectedPromptLength = chatGptPrompt.length,
                                verdict = if (verified) "VERIFIED_BLANK_OCR" else "BLOCKED_OCR",
                                reason = blockReason
                            )
                        }
                    } finally {
                        composer?.recycle()
                    }
                } finally {
                    root.recycle()
                }
            } else {
                blockReason = "ChatGPT's application window is not currently accessible."
                runCatching {
                    (application as? ZeroTapDiagnosticsApplication)?.diagnosticLoggerV2?.logComposerCheck(
                        checkNumber = ++chatGptComposerCheckCounter,
                        launchPath = if (chatGptImageHandoffPending) LaunchPath.IMAGE_SHARE else chatGptLaunchPath,
                        welcomeCards = countChatGptWelcomeSuggestionEvidence(ocrLines),
                        editable = false,
                        composerText = "",
                        expectedPromptUuid = chatGptPromptUuid,
                        expectedPromptLength = chatGptPrompt.length,
                        verdict = "BLOCKED_OCR_ROOT_UNAVAILABLE",
                        reason = blockReason
                    )
                }
                postActivity(
                    "ChatGPT new-chat evidence (content-free): " +
                        buildChatGptWelcomeOcrEvidenceSummary(
                            attempt, 0, ocrLines.size, countChatGptWelcomeSuggestionEvidence(ocrLines),
                            false, false, false, chatGptNewChatClicked, errorCode, captureDetails
                        )
                )
            }

            chatGptLastBlankChatBlockReason = if (verified) {
                "Verified blank conversation using a fresh ChatGPT-window OCR frame, recognised welcome evidence, and an empty enabled editable composer."
            } else {
                blockReason
            }
            if (verified) {
                postActivity("On-device OCR confirmed ChatGPT's fresh welcome screen and an empty editable composer; no existing conversation will be reused.")
                enterChatGptPrompt(0, generation)
            } else {
                postActivity("ChatGPT OCR blank-chat verification blocked (check ${attempt + 1}): " + blockReason.take(180))
                mainHandler.postDelayed({
                    if (chatGptActive && chatGptSessionGeneration == generation && isAutomationCurrent(generation)) {
                        prepareNewChatGptConversation(attempt + 1, generation)
                    }
                }, CHATGPT_NEW_CHAT_VERIFY_RETRY_DELAY_MS)
            }
        }
    }

    /**
     * Capture only the ChatGPT application window on Android 14+ and run ML Kit OCR
     * locally. The screenshot and recognised text are not sent to ChatGPT or logged.
     */
    private fun captureChatGptWelcomeOcr(
        generation: Long,
        onComplete: (List<String>, Int?, String) -> Unit
    ) {
        if (Build.VERSION.SDK_INT < 34) {
            onComplete(emptyList(), SCREEN_CAPTURE_BLOCK_UNVERIFIED, "window_or_api_unavailable")
            return
        }
        val expectedPackage = chatGptPackageName ?: run {
            onComplete(emptyList(), SCREEN_CAPTURE_BLOCK_UNVERIFIED, "window_or_api_unavailable")
            return
        }
        val applicationWindows = windows
            .filter { it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION }
            .sortedByDescending { chatGptWindowPriority(it.isActive, it.isFocused) }
        var chatGptWindowId: Int? = null
        var chatGptWindowActive: Boolean? = null
        var chatGptWindowFocused: Boolean? = null
        for (window in applicationWindows) {
            val candidate = window.root ?: continue
            val matches = try {
                candidate.packageName?.toString() == expectedPackage
            } finally {
                candidate.recycle()
            }
            if (matches) {
                chatGptWindowId = window.id
                chatGptWindowActive = window.isActive
                chatGptWindowFocused = window.isFocused
                break
            }
        }
        val windowId = chatGptWindowId
        val windowDetails = if (windowId == null) "window=unavailable" else
            "windowActive=" + chatGptWindowActive + "; windowFocused=" + chatGptWindowFocused
        if (windowId == null) {
            onComplete(emptyList(), SCREEN_CAPTURE_BLOCK_UNVERIFIED, windowDetails)
            return
        }

        requestScreenCapture(object : TakeScreenshotCallback {
            override fun onSuccess(screenshot: ScreenshotResult) {
                if (!isAutomationCurrent(generation)) {
                    screenshot.hardwareBuffer.close()
                    return
                }
                var sourceBitmap: Bitmap? = null
                var preparedForCleanup: Bitmap? = null
                var hardwareBufferClosed = false
                try {
                    val hardware = Bitmap.wrapHardwareBuffer(screenshot.hardwareBuffer, screenshot.colorSpace)
                    try {
                        sourceBitmap = hardware?.copy(Bitmap.Config.ARGB_8888, false)
                    } finally {
                        hardware?.recycle()
                        screenshot.hardwareBuffer.close()
                        hardwareBufferClosed = true
                    }
                    val source = sourceBitmap
                        ?: throw IllegalStateException("Could not prepare the ChatGPT window screenshot.")
                    val frameDetails = windowDetails + "; frame=" + source.width + "x" + source.height
                    val scale = minOf(1f, 1600f / maxOf(source.width, source.height).toFloat())
                    val prepared = if (scale < 1f) {
                        Bitmap.createScaledBitmap(
                            source,
                            (source.width * scale).toInt().coerceAtLeast(1),
                            (source.height * scale).toInt().coerceAtLeast(1),
                            true
                        )
                    } else {
                        source
                    }
                    if (prepared !== source) source.recycle()
                    sourceBitmap = null
                    preparedForCleanup = prepared
                    textRecognizer.process(InputImage.fromBitmap(prepared, 0))
                        .addOnCompleteListener { task ->
                            val recognisedLines = if (task.isSuccessful) {
                                try {
                                    task.result.textBlocks.flatMap { block -> block.lines.map { line -> line.text } }
                                } catch (_: Exception) {
                                    emptyList()
                                }
                            } else {
                                emptyList()
                            }
                            mainHandler.post {
                                prepared.recycle()
                                if (isAutomationCurrent(generation) && chatGptActive &&
                                    chatGptSessionGeneration == generation
                                ) {
                                    onComplete(recognisedLines, if (task.isSuccessful) null else SCREEN_CAPTURE_BLOCK_UNVERIFIED, frameDetails + "; ocr=" + (if (task.isSuccessful) "complete" else "failed"))
                                }
                            }
                        }
                    preparedForCleanup = null
                } catch (_: Exception) {
                    preparedForCleanup?.recycle()
                    sourceBitmap?.recycle()
                    if (!hardwareBufferClosed) screenshot.hardwareBuffer.close()
                    mainHandler.post {
                        if (isAutomationCurrent(generation) && chatGptActive &&
                            chatGptSessionGeneration == generation
                        ) {
                            onComplete(emptyList(), SCREEN_CAPTURE_BLOCK_UNVERIFIED, windowDetails + "; frame=prepare_failed")
                        }
                    }
                }
            }

            override fun onFailure(errorCode: Int) {
                mainHandler.post {
                    if (isAutomationCurrent(generation) && chatGptActive &&
                        chatGptSessionGeneration == generation
                    ) {
                        onComplete(emptyList(), errorCode, windowDetails + "; capture=failed")
                    }
                }
            }
        }, windowId)
    }

    private fun enterChatGptPrompt(attempt: Int, generation: Long) {
        if (!chatGptActive || chatGptSessionGeneration != generation || !isAutomationCurrent(generation)) return
        val root = chatGptRoot()
        if (root == null) {
            if (attempt >= 24) {
                finishChatGptTask("ZEROTAP_ERROR: ChatGPT did not expose its chat screen to Android accessibility. Open a normal chat and try again.", generation)
            } else {
                mainHandler.postDelayed({ enterChatGptPrompt(attempt + 1, generation) }, 900)
            }
            return
        }

        if (isRestrictedScreenOrAction(root, assistantMessageSubmission = true)) {
            root.recycle()
            finishChatGptTask("ZEROTAP_SAFETY_BLOCKED: A checkout or payment-entry screen was detected. No text was entered and no control was tapped.", generation)
            return
        }

        val editor = findEditableNode(root, assistantMessageSubmission = true)
        if (editor == null) {
            root.recycle()
            if (attempt >= 24) {
                finishChatGptTask("ZEROTAP_ERROR: ChatGPT's message box wasn't found. Make sure you're signed in and open a normal chat.", generation)
            } else {
                mainHandler.postDelayed({ enterChatGptPrompt(attempt + 1, generation) }, 900)
            }
            return
        }

        val args = Bundle().apply {
            putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, chatGptPrompt)
        }
        val typed = editor.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, args)
        editor.recycle()
        root.recycle()
        if (!typed) {
            finishChatGptTask("ZEROTAP_ERROR: ChatGPT's message box did not accept the text. No message was sent.", generation)
            return
        }

        // Let Compose/WebView commit the multi-line text, then query a fresh root.
        mainHandler.postDelayed({ submitChatGptPrompt(0, generation) }, 450)
    }

    private fun submitChatGptPrompt(attempt: Int, generation: Long) {
        if (!chatGptActive || chatGptSessionGeneration != generation || !isAutomationCurrent(generation)) return
        if (chatGptSendAttempts >= 5) {
            finishChatGptTask("ZEROTAP_ERROR: ChatGPT did not confirm the message after five Send attempts. The draft is left open; no reply was read and no project action was taken.", generation)
            return
        }
        val root = chatGptRoot()
        if (root == null) {
            if (attempt >= 7) {
                finishChatGptTask("ZEROTAP_ERROR: ChatGPT closed or changed screens before the message could be sent.", generation)
            } else mainHandler.postDelayed({ submitChatGptPrompt(attempt + 1, generation) }, 700)
            return
        }

        if (isRestrictedScreenOrAction(root, assistantMessageSubmission = true)) {
            root.recycle()
            finishChatGptTask("ZEROTAP_SAFETY_BLOCKED: A checkout or payment-entry screen was detected. No message was sent and no control was tapped.", generation)
            return
        }

        // Count only real Send attempts after a safe, live ChatGPT window is available.
        chatGptSendAttempts++
        var submitted = false
        val send = findChatGptSendNode(root) ?: findChatGptSendSibling(root, assistantMessageSubmission = true)
        if (send != null) {
            submitted = send.performAction(AccessibilityNodeInfo.ACTION_CLICK)
            if (!submitted) submitted = tapNodeCenter(send)
            send.recycle()
        }

        if (!submitted && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val editor = findEditableNode(root)
            if (editor != null) {
                // First use the editor's configured IME action.
                if (!editor.isFocused) {
                    editor.performAction(AccessibilityNodeInfo.ACTION_FOCUS)
                }
                editor.recycle()
            }
        }

        if (!submitted) {
            // On Samsung/Gboard the visible Send/Enter key belongs to the
            // input-method window, not the ChatGPT application window.
            val imeAction = findImeActionButton()
            if (imeAction != null) {
                submitted = imeAction.performAction(AccessibilityNodeInfo.ACTION_CLICK)
                if (!submitted) submitted = tapNodeCenter(imeAction)
                imeAction.recycle()
            }
        }
        root.recycle()

        if (!submitted && chatGptSendAttempts < 5) {
            mainHandler.postDelayed({ submitChatGptPrompt(0, generation) }, 700)
            return
        }
        if (!submitted) {
            finishChatGptTask("ZEROTAP_ERROR: I entered your message, but ChatGPT did not expose a working Send button or keyboard Send action. Your draft is still open; no send was confirmed.", generation)
            return
        }

        chatGptSendActionAccepted = true
        postActivity("ChatGPT Send action accepted by Android; waiting for visible message receipt.")
        chatGptStartedAt = System.currentTimeMillis()
        chatGptAwaitingSubmission = true
        chatGptSubmissionChecks = 0
        chatGptLastSnapshot = ""
        chatGptStablePolls = 0
        mainHandler.postDelayed(chatGptPollRunnable, 500)
    }

    private val chatGptPollRunnable = object : Runnable {
        override fun run() {
            val generation = chatGptSessionGeneration
            if (!chatGptActive || !isAutomationCurrent(generation) || chatGptReplyReading) return
            chatGptPolls++
            if (System.currentTimeMillis() - chatGptStartedAt > 120_000L) {
                finishChatGptTask("ZEROTAP_ERROR: ChatGPT did not produce a complete readable response within two minutes. Its screen is left open.", generation)
                return
            }

            val root = chatGptRoot()
            if (root == null) {
                mainHandler.postDelayed(this, CHATGPT_ROOT_RETRY_DELAY_MS)
                return
            }
            val lines = collectChatGptLines(root)
            val snapshot = lines.joinToString("\n").take(18000)
            val lower = snapshot.lowercase()
            val generating = lines.any { line ->
                line.trim().equals("stop", true) ||
                    line.trim().equals("stop generating", true) ||
                    line.trim().equals("stop response", true) ||
                    line.trim().equals("stop streaming", true) ||
                    line.trim().equals("cancel response", true)
            }
            val composer = findEditableNode(root, assistantMessageSubmission = true)
            val composerFound = composer != null
            val composerText = composer?.text?.toString().orEmpty()
            composer?.recycle()
            if (chatGptAwaitingSubmission) {
                runCatching {
                    (application as? ZeroTapDiagnosticsApplication)?.diagnosticLoggerV2?.logComposerCheck(
                        checkNumber = ++chatGptComposerCheckCounter,
                        launchPath = if (chatGptImageHandoffPending) LaunchPath.IMAGE_SHARE else chatGptLaunchPath,
                        welcomeCards = countChatGptWelcomeSuggestionEvidence(lines),
                        editable = composerFound,
                        composerText = composerText,
                        expectedPromptUuid = chatGptPromptUuid,
                        expectedPromptLength = chatGptPrompt.length,
                        verdict = if (composerText.isBlank()) "SUBMISSION_PENDING_EMPTY" else "SUBMISSION_PENDING_DRAFT",
                        reason = if (composerText.isBlank()) "Waiting for visible unique task-message receipt." else "Draft remains in composer; no reply is accepted."
                    )
                }
            }
            val promptStartVisible = chatGptPromptIsVisible(lines.toList(), chatGptReplyPromptStartAnchor)
            val promptEndVisible = chatGptPromptIsVisible(lines.toList(), chatGptReplyPromptAnchor)
            // Both markers carry the same unique per-task token. Accept either one
            // because expanding the prompt can scroll its start off-screen; the
            // end marker remains the sole assistant-reply extraction boundary.
            chatGptUserMessageVisible = chatGptTaskMessageMarkerVisible(
                lines = lines.toList(),
                promptStartAnchor = chatGptReplyPromptStartAnchor,
                promptEndAnchor = chatGptReplyPromptAnchor
            ) && composerText.isBlank()
            val expandControlVisible = lines.any { line ->
                isChatGptExpandPromptControl(line, null, null)
            }
            val collapsedPrompt = !chatGptAwaitingSubmission && !generating &&
                promptStartVisible && !promptEndVisible
            if (chatGptPromptExpandPendingVerification && promptEndVisible) {
                chatGptPromptExpandVerified = true
                chatGptPromptExpandPendingVerification = false
                postActivity("ChatGPT prompt expansion was verified: its unique end-of-prompt boundary is visible.")
            }
            if (!collapsedPrompt) {
                chatGptPromptBoundaryMissingSinceMs = 0L
                chatGptPromptExpandAttempts = 0
            } else if (chatGptPromptBoundaryMissingSinceMs == 0L) {
                chatGptPromptBoundaryMissingSinceMs = System.currentTimeMillis()
            }
            val shouldTryPromptExpansion = collapsedPrompt && shouldExpandChatGptPrompt(
                promptStartVisible,
                promptEndVisible,
                expandControlVisible,
                chatGptPromptExpandAttempts
            )
            var promptExpanded = false
            if (shouldTryPromptExpansion) {
                // Count every attempt, including an accessibility lookup miss, to avoid a retry loop.
                chatGptPromptExpandAttempts++
                chatGptPromptExpandAttempted = true
                val expandNode = findChatGptPromptExpandNode(root, chatGptReplyPromptStartAnchor)
                if (expandNode != null) {
                    promptExpanded = try {
                        expandNode.performAction(AccessibilityNodeInfo.ACTION_CLICK) || tapNodeCenter(expandNode)
                    } finally {
                        expandNode.recycle()
                    }
                }
                if (promptExpanded) {
                    chatGptPromptExpandPendingVerification = true
                    postActivity("Expanded the current ZeroTap task prompt in ChatGPT to expose its reply-capture boundary.")
                } else {
                    postActivity("ChatGPT exposed Show more, but ZeroTap could not activate the prompt expansion control.")
                }
            }
            root.recycle()

            if (collapsedPrompt && !chatGptPromptExpansionLogged) {
                chatGptPromptExpansionLogged = true
                postActivity("ChatGPT's ZeroTap prompt is collapsed: its start marker is visible but its end-of-prompt boundary is hidden.")
            }
            if (promptExpanded) {
                mainHandler.postDelayed(this, 500)
                return
            }
            if (shouldFailCollapsedPromptCapture(
                    promptStartVisible = promptStartVisible,
                    promptEndVisible = promptEndVisible,
                    elapsedMillis = System.currentTimeMillis() - chatGptPromptBoundaryMissingSinceMs,
                    isGenerating = generating,
                    awaitingSubmission = chatGptAwaitingSubmission
                )
            ) {
                finishChatGptTask(
                    "ZEROTAP_ERROR: ChatGPT's ZeroTap prompt remained collapsed and its unique reply boundary could not be exposed after two guarded expansion attempts. No assistant reply or device action was accepted.",
                    generation
                )
                return
            }

            if (chatGptAwaitingSubmission) {
                if (chatGptSubmissionConfirmed(
                        composerFound,
                        composerText,
                        generating,
                        chatGptUserMessageVisible
                    )
                ) {
                    chatGptSubmissionVerified = true
                    postActivity("ChatGPT's unique task-message marker is visible and the composer is clear or generation has begun; submission confirmed.")
                    chatGptAwaitingSubmission = false
                    chatGptStartedAt = System.currentTimeMillis()
                    chatGptLastSnapshot = ""
                    chatGptStablePolls = 0
                    mainHandler.postDelayed(this, 500)
                } else {
                    chatGptSubmissionChecks++
                    val composerStillHasPrompt =
                        chatGptComposerStillContainsPrompt(composerText, chatGptPrompt)
                    if (!generating && composerStillHasPrompt && chatGptSubmissionChecks >= 5) {
                        if (chatGptSendAttempts < 5) {
                            // Retry only when the complete original draft is still in the
                            // composer and no generation indicator is present.
                            chatGptSubmissionChecks = 0
                            mainHandler.postDelayed({
                                submitChatGptPrompt(0, generation)
                            }, 250)
                        } else {
                            finishChatGptTask("ZEROTAP_ERROR: The original draft remained in ChatGPT after five Send attempts. No reply was read and no project action was taken.", generation)
                        }
                    } else if (chatGptSubmissionChecks >= 10) {
                        finishChatGptTask("ZEROTAP_ERROR: ChatGPT submission could not be verified. The composer state was ambiguous, so ZeroTap stopped without reading a reply or taking project action.", generation)
                    } else {
                        mainHandler.postDelayed(this, 500)
                    }
                }
                return
            }
            val responseLines = extractFreshChatGptReplyLines(
                currentLines = lines.toList(),
                promptAnchor = chatGptReplyPromptAnchor
            )
            val response = responseLines.joinToString("\n").take(16000).trim()
            // Check the fresh reply immediately so even a short upload-limit banner
            // can trigger the one-shot text fallback without waiting for a long answer.
            if (!generating && retryChatGptWithoutImageAfterLimit(response, generation)) return
            val elapsed = System.currentTimeMillis() - chatGptStartedAt

            if (!generating && response.isNotBlank()) {
                if (response == chatGptLastSnapshot) chatGptStablePolls++ else chatGptStablePolls = 0
                val completeSupportedJson = hasCompleteSupportedChatGptJsonObject(response)
                val assistantFooterVisible = hasChatGptAssistantReplyFooter(lines)
                if (shouldStartChatGptFullReplyRead(
                        response = response,
                        generating = generating,
                        elapsedMillis = elapsed,
                        stablePolls = chatGptStablePolls,
                        hasCompleteSupportedJson = completeSupportedJson,
                        hasAssistantReplyFooter = assistantFooterVisible
                    )
                ) {
                    beginChatGptFullReplyRead(generation)
                    return
                }
            } else {
                chatGptStablePolls = 0
            }

            chatGptLastSnapshot = response
            mainHandler.postDelayed(this, CHATGPT_REPLY_POLL_DELAY_MS)
        }
    }

    private fun findChatGptScrollNode(node: AccessibilityNodeInfo?): AccessibilityNodeInfo? {
        if (node == null) return null
        var best: AccessibilityNodeInfo? = null
        var bestArea = 0L

        fun visit(current: AccessibilityNodeInfo?) {
            if (current == null) return
            if (current.isScrollable && current.isVisibleToUser) {
                val bounds = Rect()
                current.getBoundsInScreen(bounds)
                val area = bounds.width().coerceAtLeast(0).toLong() *
                    bounds.height().coerceAtLeast(0).toLong()
                if (area > bestArea) {
                    best?.recycle()
                    best = AccessibilityNodeInfo.obtain(current)
                    bestArea = area
                }
            }
            for (index in 0 until current.childCount) {
                val child = current.getChild(index) ?: continue
                visit(child)
                child.recycle()
            }
        }

        visit(node)
        return best
    }

    /**
     * Prefer Android's semantic scroll action. If ChatGPT's WebView does not
     * expose a scrollable accessibility node, fall back to a controlled swipe
     * inside the application's central conversation area.
     */
    private fun performChatGptScroll(root: AccessibilityNodeInfo, backwards: Boolean): Boolean {
        if (isRestrictedScreenOrAction(root)) {
            postActivity("Blocked: assistant scrolling on a purchase or payment screen")
            return false
        }
        val scrollNode = findChatGptScrollNode(root)
        if (scrollNode != null) {
            val moved = try {
                scrollNode.performAction(
                    if (backwards) AccessibilityNodeInfo.ACTION_SCROLL_BACKWARD
                    else AccessibilityNodeInfo.ACTION_SCROLL_FORWARD
                )
            } catch (_: Exception) {
                false
            } finally {
                scrollNode.recycle()
            }
            if (moved) return true
        }

        return try {
            val bounds = Rect()
            root.getBoundsInScreen(bounds)
            if (bounds.isEmpty || bounds.width() < 100 || bounds.height() < 260) return false
            val x = bounds.centerX().toFloat()
            val upperY = bounds.top + (bounds.height() * 0.32f)
            val lowerY = bounds.top + (bounds.height() * 0.72f)
            val path = Path().apply {
                if (backwards) {
                    moveTo(x, lowerY)
                    lineTo(x, upperY)
                } else {
                    moveTo(x, upperY)
                    lineTo(x, lowerY)
                }
            }
            val gesture = GestureDescription.Builder()
                .addStroke(GestureDescription.StrokeDescription(path, 0, 220))
                .build()
            dispatchGesture(gesture, null, null)
        } catch (_: Exception) {
            false
        }
    }

    private fun beginChatGptFullReplyRead(generation: Long) {
        if (!chatGptActive || chatGptSessionGeneration != generation || !isAutomationCurrent(generation) || chatGptReplyReading) return
        chatGptReplyReading = true
        chatGptReplyPages.clear()
        chatGptReplyScrollAttempts = 0
        chatGptReplyLastPage = null
        chatGptReplyRepeatedPages = 0
        chatGptReplyRootRetries = 0
        chatGptReplyPositioningAttempts = 0
        chatGptReplyPositioningLastPage = null
        chatGptReplyPositioningRepeatedPages = 0
        if (chatGptReplyPromptAnchor.isBlank()) {
            chatGptReplyReading = false
            finishChatGptTask(
                "ZEROTAP_ERROR: ChatGPT reply capture has no unique end-of-prompt boundary. No device or project action was attempted.",
                generation
            )
            return
        }
        positionChatGptReplyAtBottom(generation)
    }

    /**
     * Prompt expansion can leave ChatGPT scrolled above the answer. First
     * settle at the newest viewport, then collect pages backwards to the
     * unique prompt boundary.
     */
    private fun positionChatGptReplyAtBottom(generation: Long) {
        if (!chatGptActive || chatGptSessionGeneration != generation ||
            !isAutomationCurrent(generation) || !chatGptReplyReading
        ) return

        val root = chatGptRoot()
        if (root == null) {
            if (chatGptReplyRootRetries++ < 3) {
                mainHandler.postDelayed({ positionChatGptReplyAtBottom(generation) }, CHATGPT_ROOT_RETRY_DELAY_MS)
            } else {
                postActivity("ChatGPT latest-reply positioning could not read the app window; continuing with bounded capture.")
                chatGptReplyRootRetries = 0
                collectNextChatGptReplyPage(generation)
            }
            return
        }

        val page = collectChatGptLines(root).toList()
        if (page == chatGptReplyPositioningLastPage) {
            chatGptReplyPositioningRepeatedPages++
        } else {
            chatGptReplyPositioningRepeatedPages = 0
            chatGptReplyPositioningLastPage = page
        }
        val shouldScroll = shouldContinueChatGptReplyPositioning(
            previousPage = if (chatGptReplyPositioningRepeatedPages == 0) null else chatGptReplyPositioningLastPage,
            currentPage = page,
            repeatedPageCount = chatGptReplyPositioningRepeatedPages,
            attempts = chatGptReplyPositioningAttempts
        )
        val moved = try {
            shouldScroll && performChatGptScroll(root, backwards = false)
        } finally {
            root.recycle()
        }

        if (moved) {
            chatGptReplyPositioningAttempts++
            mainHandler.postDelayed(
                { positionChatGptReplyAtBottom(generation) },
                CHATGPT_REPLY_POSITIONING_POLL_DELAY_MS
            )
            return
        }

        postActivity(
            "ChatGPT reply capture positioned at latest viewport: forwardScrolls=$chatGptReplyPositioningAttempts; " +
                "stableRepeats=$chatGptReplyPositioningRepeatedPages."
        )
        chatGptReplyRootRetries = 0
        chatGptReplyPages.clear()
        chatGptReplyScrollAttempts = 0
        chatGptReplyLastPage = null
        chatGptReplyRepeatedPages = 0
        collectNextChatGptReplyPage(generation)
    }

    /**
     * Start at the newest visible answer, then scroll backwards until the
     * current user prompt is found. This reads long replies across viewports
     * while excluding all older messages in the same ChatGPT conversation.
     */
    private fun collectNextChatGptReplyPage(generation: Long) {
        if (!chatGptActive || chatGptSessionGeneration != generation ||
            !isAutomationCurrent(generation) || !chatGptReplyReading
        ) return

        val root = chatGptRoot()
        if (root == null) {
            if (chatGptReplyRootRetries++ < 3) {
                mainHandler.postDelayed({ collectNextChatGptReplyPage(generation) }, 450)
            } else {
                finishChatGptFullReplyRead(generation)
            }
            return
        }

        val lines = collectChatGptLines(root).toList()
        if (lines == chatGptReplyLastPage) {
            chatGptReplyRepeatedPages++
        } else {
            chatGptReplyRepeatedPages = 0
            chatGptReplyLastPage = lines
            chatGptReplyPages.add(lines)
        }

        val promptVisible = chatGptPromptIsVisible(lines, chatGptReplyPromptAnchor)
        val shouldScrollBack = shouldContinueChatGptReplyPageCollection(
            promptVisible = promptVisible,
            repeatedPageCount = chatGptReplyRepeatedPages,
            scrollAttempts = chatGptReplyScrollAttempts
        )
        val scrolled = try {
            shouldScrollBack && performChatGptScroll(root, backwards = true)
        } finally {
            root.recycle()
        }

        if (!isAutomationCurrent(generation)) return
        if (scrolled) {
            chatGptReplyScrollAttempts++
            mainHandler.postDelayed({ collectNextChatGptReplyPage(generation) }, CHATGPT_REPLY_PAGE_POLL_DELAY_MS)
        } else {
            finishChatGptFullReplyRead(generation)
        }
    }

    private fun deviceActionCaptureReject(reply: String): ParseRejectCode {
        val open = "---DEVICE_ACTION---"
        val start = reply.indexOf(open)
        if (start < 0) return ParseRejectCode.MISSING_OPEN_MARKER
        val endMarkers = listOf("---ENDDEVICE_ACTION---", "---END_DEVICE_ACTION---")
        val end = endMarkers.mapNotNull { marker ->
            val index = reply.indexOf(marker, start + open.length)
            if (index >= 0) index to marker else null
        }.minByOrNull { it.first } ?: return ParseRejectCode.MISSING_END_MARKER
        val body = reply.substring(start + open.length, end.first).trim()
        if (body.isBlank()) return ParseRejectCode.EMPTY_BLOCK_BODY
        if (reply.substring(0, start).isNotBlank() || reply.substring(end.first + end.second.length).isNotBlank()) {
            return ParseRejectCode.TRAILING_TEXT_AFTER_END
        }
        val json = runCatching { JSONObject(body) }.getOrNull() ?: return ParseRejectCode.INVALID_JSON
        return if (isSupportedZeroTapDeviceAction(json.optString("type").trim())) ParseRejectCode.NONE
        else ParseRejectCode.WRONG_CONTRACT
    }

    private fun finishChatGptFullReplyRead(generation: Long) {
        if (!chatGptActive || chatGptSessionGeneration != generation ||
            !isAutomationCurrent(generation) || !chatGptReplyReading
        ) return

        val merged = mergeChatGptReplyPages(
            pagesBottomToTop = chatGptReplyPages,
            promptAnchor = chatGptReplyPromptAnchor,
            maxChars = 22000
        )
        val capturedLines = chatGptReplyPages.flatten()
        val assistantFooter = hasChatGptAssistantReplyFooter(capturedLines)
        val rawScopedReply = merged.text
        val strippedReply = stripChatGptReplyEdgeUiLabels(rawScopedReply).trim()
        val strippedChromeLines = (rawScopedReply.lines().size - strippedReply.lines().size).coerceAtLeast(0)
        val hasActionStart = strippedReply.contains("---DEVICE_ACTION---")
        val hasActionEnd = strippedReply.contains("---ENDDEVICE_ACTION---") ||
            strippedReply.contains("---END_DEVICE_ACTION---")
        val actionBlockReject = if (hasActionStart) deviceActionCaptureReject(strippedReply) else null
        val quality = when {
            !merged.promptBoundaryFound -> ReplyCaptureQuality.PROMPT_BOUNDARY_MISSING
            rawScopedReply.isBlank() -> ReplyCaptureQuality.NO_REPLY
            strippedReply.isBlank() -> ReplyCaptureQuality.UI_ONLY
            rawScopedReply.contains("middle of the GPT reply omitted", ignoreCase = true) ->
                ReplyCaptureQuality.PARTIAL_REPLY
            actionBlockReject != null && actionBlockReject != ParseRejectCode.NONE ->
                ReplyCaptureQuality.MALFORMED_REPLY
            (strippedReply.contains("---READ:") && !strippedReply.contains("---ENDREAD---")) ||
                (strippedReply.contains("---FILE:") && !strippedReply.contains("---ENDFILE---")) ||
                (strippedReply.contains("---REPORT---") && !strippedReply.contains("---ENDREPORT---")) ->
                ReplyCaptureQuality.MALFORMED_REPLY
            else -> ReplyCaptureQuality.VALID_REPLY
        }
        runCatching {
            (application as? ZeroTapDiagnosticsApplication)?.diagnosticLoggerV2?.logReplyCapture(
                attempt = chatGptReplyScrollAttempts + 1,
                retryRound = if (chatGptImageTextFallbackUsed) 1 else 0,
                expectedUuid = chatGptPromptUuid.ifBlank { "unknown" },
                foundUuid = if (merged.promptBoundaryFound) chatGptPromptUuid else null,
                expandAttempted = chatGptPromptExpandAttempted,
                expandVerified = chatGptPromptExpandVerified,
                boundaryVisible = merged.promptBoundaryFound,
                pages = chatGptReplyPages.size,
                rawChars = capturedLines.joinToString("\n").length,
                scopedChars = rawScopedReply.length,
                strippedChromeLines = strippedChromeLines,
                footerFound = assistantFooter,
                quality = quality
            )
        }
        postActivity(
            "ChatGPT reply capture diagnostics: pages=${chatGptReplyPages.size}; forwardScrolls=$chatGptReplyPositioningAttempts; " +
                "backwardScrolls=$chatGptReplyScrollAttempts; promptBoundary=${merged.promptBoundaryFound}; " +
                "replyChars=${strippedReply.length}; strippedChromeLines=$strippedChromeLines; " +
                "assistantFooter=$assistantFooter; captureQuality=${quality.name}; " +
                "deviceActionStart=$hasActionStart; deviceActionEnd=$hasActionEnd."
        )
        val result = if (quality == ReplyCaptureQuality.VALID_REPLY) {
            "CHATGPT_FULL_REPLY_CAPTURED: ZeroTap scoped the assistant content after the unique prompt boundary and removed recognised ChatGPT UI chrome.\n\n" +
                strippedReply
        } else {
            "CHATGPT_CONTEXT_INCOMPLETE: Reply capture rejected with quality ${quality.name}; promptBoundary=${merged.promptBoundaryFound}, scopedChars=${rawScopedReply.length}, strippedChars=${strippedReply.length}. UI chrome, partial content, or an incomplete block cannot authorize an action.\n\n" +
                "No device action or project-file change was attempted."
        }
        restoreChatGptReplyToBottom(result, 0, generation)
    }

    /** Return ChatGPT to its newest message before handing control back to ZeroTap. */
    private fun restoreChatGptReplyToBottom(result: String, attempts: Int, generation: Long) {
        if (!chatGptActive || chatGptSessionGeneration != generation ||
            !isAutomationCurrent(generation) || !chatGptReplyReading
        ) return

        if (attempts >= chatGptReplyScrollAttempts + 2) {
            chatGptReplyReading = false
            finishChatGptTask(result, generation)
            return
        }
        val root = chatGptRoot()
        if (root == null) {
            chatGptReplyReading = false
            finishChatGptTask(result, generation)
            return
        }
        val moved = try {
            performChatGptScroll(root, backwards = false)
        } finally {
            root.recycle()
        }
        if (!isAutomationCurrent(generation)) return
        if (moved) {
            mainHandler.postDelayed({
                restoreChatGptReplyToBottom(result, attempts + 1, generation)
            }, 180)
        } else {
            chatGptReplyReading = false
            finishChatGptTask(result, generation)
        }
    }

    /**
     * If ChatGPT explicitly rejects the image/file upload, retry the same prompt
     * once as text in the current conversation. Keep local reference analysis,
     * and never claim GPT saw the original pixels.
     */
    private fun retryChatGptWithoutImageAfterLimit(
        result: String,
        generation: Long
    ): Boolean {
        if (!chatGptImageHandoffPending || chatGptImageTextFallbackUsed ||
            !ChatGptImageLimitFallback.isExplicitImageUploadLimitMessage(result)
        ) return false
        val textOnlyPrompt = chatGptTextOnlyFallbackPrompt.takeIf { it.isNotBlank() } ?: return false

        chatGptImageTextFallbackUsed = true
        chatGptImageHandoffPending = false
        chatGptImageNotAttached = true
        val fallbackPromptUuid = UUID.randomUUID().toString()
        val promptBoundary = buildChatGptPromptBoundary(textOnlyPrompt, fallbackPromptUuid)
        chatGptPrompt = promptBoundary.prompt
        chatGptPromptUuid = fallbackPromptUuid
        chatGptLaunchPath = LaunchPath.FOLLOW_UP_RETRY
        chatGptComposerCheckCounter = 0
        chatGptPromptExpandAttempted = false
        chatGptPromptExpandVerified = false
        chatGptPromptExpandPendingVerification = false
        runCatching {
            (application as? ZeroTapDiagnosticsApplication)?.diagnosticLoggerV2?.logPromptPrepared(
                uuid = fallbackPromptUuid,
                fullPrompt = chatGptPrompt,
                allowedContracts = if (chatGptPrompt.contains("APP-ONLY TASK:", true)) listOf("DEVICE_ACTION_JSON", "REPORT_JSON") else listOf("DEVICE_ACTION", "READ", "FILE", "REPORT"),
                saveExportAllowed = false,
                intentAction = null,
                extraText = null
            )
        }
        chatGptReplyPromptAnchor = promptBoundary.anchor
        chatGptReplyPromptStartAnchor = promptBoundary.startAnchor
        chatGptPromptExpandAttempts = 0
        chatGptPromptExpansionLogged = false
        chatGptPromptBoundaryMissingSinceMs = 0L
        clearChatGptSharedScreenshot()
        chatGptStartedAt = System.currentTimeMillis()
        chatGptLastSnapshot = ""
        chatGptStablePolls = 0
        chatGptPolls = 0
        chatGptAwaitingSubmission = false
        chatGptSubmissionChecks = 0
        chatGptSendAttempts = 0
        chatGptSendActionAccepted = false
        chatGptUserMessageVisible = false
        chatGptSubmissionVerified = false
        chatGptReplyPages.clear()
        chatGptReplyScrollAttempts = 0
        chatGptReplyReading = false
        chatGptReplyLastPage = null
        chatGptReplyRepeatedPages = 0
        chatGptReplyRootRetries = 0
        postActivity("ChatGPT rejected the image upload limit. Retrying this request once as text with local reference analysis; no original pixels are claimed.")
        mainHandler.postDelayed({
            if (chatGptActive && chatGptSessionGeneration == generation && isAutomationCurrent(generation)) {
                enterChatGptPrompt(0, generation)
            }
        }, 450)
        return true
    }

    private fun finishChatGptTask(result: String, generation: Long = chatGptSessionGeneration) {
        if (!chatGptActive || chatGptSessionGeneration != generation || !isAutomationCurrent(generation)) return
        if (retryChatGptWithoutImageAfterLimit(result, generation)) return
        val imageWasNotAttached = chatGptImageNotAttached
        val resultForCallback = if (imageWasNotAttached) {
            "CHATGPT_IMAGE_NOT_ATTACHED: ZeroTap could not deliver screenshot pixels to ChatGPT for this turn. Coordinate taps based on the image are disabled.\n\n" + result
        } else result
        chatGptActive = false
        mainHandler.removeCallbacks(chatGptPollRunnable)
        chatGptPackageName = null
        chatGptPrompt = ""
        chatGptTextOnlyFallbackPrompt = ""
        chatGptImageHandoffPending = false
        chatGptImageTextFallbackUsed = false
        chatGptImageNotAttached = false
        clearChatGptSharedScreenshot()
        chatGptReplyReading = false
        chatGptReplyPages.clear()
        chatGptReplyPositioningAttempts = 0
        chatGptReplyPositioningLastPage = null
        chatGptReplyPositioningRepeatedPages = 0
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
            mainHandler.postDelayed({ if (isAutomationCurrent(generation)) callback(resultForCallback.take(24000)) }, 700)
        } else {
            showPanel()
            panelResult?.text = resultForCallback.take(24000)
        }
    }

    private fun makeButton(label: String, action: () -> Unit) = Button(this).apply {
        text = label
        textSize = 11f
        isAllCaps = false
        setOnClickListener { action() }
    }

    private fun hidePanel() {
        panel?.let { safeRemoveView(it) }
        panel = null
        panelLayoutParams = null
        panelResult = null
        panelActivityLog = null
        panelRunSummary = null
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
        if (panelView != null) safeRemoveView(panelView)
        val bubbleView = bubble
        if (bubbleView != null) safeRemoveView(bubbleView)
        bubble = null
        bubbleStatus = null
        bubbleStop = null
        requestScreenCapture(object : TakeScreenshotCallback {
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
    fun readScreenWithVision(
        preferGemma: Boolean = false,
        requireActiveAutomation: Boolean = false,
        onResult: ((String) -> Unit)? = null
    ) {
        fun publishResult(message: String) {
            val visibleMessage = message.take(12000)
            panelResult?.text = visibleMessage
            onResult?.invoke(visibleMessage)
        }

        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            publishResult("On-device screen capture requires Android 11 or newer.")
            return
        }
        val model = LocalLanguageModel.active
        if (preferGemma && model == null) {
            publishResult("Gemma 4 E2B is not loaded. Open ZeroTap and wait for Local AI to show Ready, then retry.")
            return
        }
        if (model == null && VisionPsy2Model.active == null && TurboVisionModel.active == null) {
            publishResult("No local vision model is loaded. Import Gemma, VisionPsy2, or Turbo first.")
            return
        }
        if (visionBusy) {
            publishResult("ZeroTap is already analysing a screenshot.")
            return
        }

        val generation = automationGate.currentGeneration()
        visionBusy = true
        panelResult?.text = "Capturing screen for private on-device analysis…"
        val panelView = panel
        val savedParams = panelLayoutParams
        if (panelView != null) safeRemoveView(panelView)

        requestScreenCapture(object : TakeScreenshotCallback {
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
                        publishResult("Couldn't prepare the screenshot for local AI.")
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
                            val prompt = "Please explain what is visible on this Android screen. Identify the app or editor, read important visible text, and describe important controls, errors, dialogs and the current state. Be concise and do not guess at unreadable text."
                            val answer = if (preferGemma) {
                                val gemma = model ?: throw IllegalStateException("Gemma 4 E2B is not loaded.")
                                "Gemma 4 E2B visual analysis:\n" + gemma.describeImage(imageBytes, prompt)
                            } else {
                                describeScreenWithFallback(
                                    visionPsy2Describe = VisionPsy2Model.active?.let { visionPsy2 ->
                                        { visionPsy2.describeScreen(imageBytes) { isAutomationCurrent(generation) } }
                                    },
                                    turboDescribe = TurboVisionModel.active?.let { fastVision ->
                                        { fastVision.describeScreen(imageBytes) }
                                    },
                                    gemmaDescribe = model?.let { gemma ->
                                        { gemma.describeImage(imageBytes, prompt) }
                                    }
                                ).description
                            }
                            mainHandler.post {
                                if (requireActiveAutomation && !isAutomationCurrent(generation)) {
                                    visionBusy = false
                                    return@post
                                }
                                visionBusy = false
                                publishResult(answer)
                                postActivity(if (preferGemma) "Gemma 4 E2B completed a private screenshot analysis." else "Local vision model completed a private screenshot analysis.")
                            }
                        } catch (error: Exception) {
                            mainHandler.post {
                                visionBusy = false
                                publishResult("Local screen analysis failed: ${error.localizedMessage ?: "unknown error"}")
                            }
                        }
                    }
                } catch (error: Exception) {
                    sourceBitmap?.recycle()
                    restorePanelAfterCapture(panelView, savedParams)
                    visionBusy = false
                    publishResult("Couldn't analyse this screenshot: ${error.localizedMessage ?: "unknown error"}")
                }
            }

            override fun onFailure(errorCode: Int) {
                restorePanelAfterCapture(panelView, savedParams)
                visionBusy = false
                publishResult("Android couldn't capture this screen (error $errorCode). Check that screen capture is allowed.")
            }
        })
    }

    /** Resolves the actual foreground app identity for every screen observation. */
    private fun describeCurrentAppContext(): String {
        return try {
            val appWindow = windows.firstOrNull {
                it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION && it.isActive
            } ?: windows.firstOrNull {
                it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION
            }
            val activeWindow = windows.firstOrNull {
                it.isActive && it.type != android.view.accessibility.AccessibilityWindowInfo.TYPE_ACCESSIBILITY_OVERLAY
            } ?: appWindow
            val root = appWindow?.root ?: rootInActiveWindow
            try {
                val packageName = root?.packageName?.toString()
                val rootClassName = root?.className?.toString()
                val appLabel = try {
                    packageName?.let { packageManager.getApplicationInfo(it, 0) }
                        ?.let { packageManager.getApplicationLabel(it).toString() }
                } catch (_: Exception) {
                    packageName
                }
                val windowType = when (activeWindow?.type) {
                    android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION -> "APPLICATION"
                    android.view.accessibility.AccessibilityWindowInfo.TYPE_SYSTEM -> "SYSTEM"
                    android.view.accessibility.AccessibilityWindowInfo.TYPE_INPUT_METHOD -> "INPUT_METHOD"
                    else -> "OTHER"
                }
                val windowTitle = (activeWindow?.title ?: appWindow?.title)?.toString()
                formatAppScreenContext(
                    appLabel = appLabel,
                    packageName = packageName,
                    windowTitle = windowTitle,
                    windowType = windowType,
                    rootClassName = rootClassName,
                    isActive = activeWindow?.isActive == true,
                    isFocused = activeWindow?.isFocused == true
                )
            } finally {
                root?.recycle()
            }
        } catch (error: Exception) {
            formatAppScreenContext(null, null, null, null, null, false, false) +
                "\nContext lookup warning: " + (error.localizedMessage ?: "unknown Android window error")
        }
    }

    fun captureCurrentScreenDescription(
        preferAccessibilityFastPath: Boolean = false,
        includeControlsInObservation: Boolean = true,
        onComplete: (String) -> Unit
    ) {
        clearPendingBlenderScreenshot()
        val appContext = describeCurrentAppContext()
        val observedPackageName = Regex("(?m)^Package:\\s*([A-Za-z0-9._]+)\\s*$")
            .find(appContext)?.groupValues?.getOrNull(1)
        val observedBlenderScreen = isBlenderPackage(observedPackageName)
        val model = LocalLanguageModel.active
        val hasLocalVision = model != null || VisionPsy2Model.active != null || TurboVisionModel.active != null
        var preferredPathVisibleText: String? = null
        var preferredPathControls: String? = null
        if (preferAccessibilityFastPath && visionBusy) {
            onComplete("SCREEN_OBSERVATION_ERROR: Another local screen analysis is already running.")
            return
        }
        if (preferAccessibilityFastPath) {
            val visibleText = readVisibleText()
            val controls = describeInteractiveControls()
            preferredPathVisibleText = visibleText
            preferredPathControls = if (includeControlsInObservation) controls else ""
            if (visibleText.startsWith("SAFETY_BLOCKED:") || controls.startsWith("SAFETY_BLOCKED:")) {
                onComplete("SCREEN_OBSERVATION_ERROR: A purchase or payment screen was detected. No screen content was returned.")
                return
            }
            val hasUsefulText = visibleText.isNotBlank() &&
                !visibleText.startsWith("No accessible screen content") &&
                !visibleText.startsWith("No readable text exposed")
            val hasUsefulControls = controls.lineSequence().any { line ->
                Regex("""^\s*\d+\. .+bounds=""").containsMatchIn(line)
            }
            val visualWorkspace = observedBlenderScreen ||
                observedPackageName.orEmpty().contains("godot", ignoreCase = true)
            if (shouldUseAccessibilityFastPath(
                    preferred = true,
                    visualWorkspace = visualWorkspace,
                    hasUsefulText = hasUsefulText,
                    hasUsefulControls = hasUsefulControls,
                    hasLocalVisionModel = hasLocalVision
                )
            ) {
                onComplete(includeAppScreenContext(appContext, buildString {
                    append("TEXT_ONLY_SCREEN_OBSERVATION (fast accessibility path; no screenshot or local vision inference was used).\n")
                    append("VISIBLE ACCESSIBILITY TEXT:\n").append(visibleText.take(7000)).append("\n\n")
                    if (includeControlsInObservation) {
                        append("VISIBLE INTERACTIVE CONTROLS AND BOUNDS:\n").append(controls.take(6000)).append("\n\n")
                    }
                    append("LIMITATION: Controls or content not exposed by Android accessibility are omitted. This is not a screenshot or pixel-level visual analysis.")
                }))
                return
            }
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            val visibleText = readVisibleText()
            val controls = describeInteractiveControls()
            if (visibleText.startsWith("SAFETY_BLOCKED:") || controls.startsWith("SAFETY_BLOCKED:")) {
                onComplete("SCREEN_OBSERVATION_ERROR: Purchase/payment screen detected. No screen content was returned.")
            } else {
                onComplete(
                    includeAppScreenContext(
                        appContext,
                        "TEXT_ONLY_SCREEN_OBSERVATION (Android 10/API 29; screenshot API unavailable).\\n" +
                            "VISIBLE ACCESSIBILITY TEXT:\\n" + visibleText.take(6000) +
                            (if (includeControlsInObservation) "\\n\\nVISIBLE CONTROLS:\\n" + controls.take(5000) else "") +
                            "\\n\\nLIMITATION: No screenshot or pixel-level visual confirmation is available on this Android version."
                    )
                )
            }
            return
        }
        if (visionBusy) { onComplete("SCREEN_OBSERVATION_ERROR: Another local screen analysis is already running."); return }
        val generation = automationGate.currentGeneration()
        val applicationWindow = windows.firstOrNull {
            it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION && it.isActive
        } ?: windows.firstOrNull {
            it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION
        }
        val screenshotWindowId = if (Build.VERSION.SDK_INT >= 34) applicationWindow?.id else null
        val screenshotAppBounds = Rect()
        val boundsRoot = applicationWindow?.root
        try {
            boundsRoot?.getBoundsInScreen(screenshotAppBounds)
        } finally {
            boundsRoot?.recycle()
        }
        val screenshotIsWindowCapture = screenshotWindowId != null
        val safetyRoot = applicationWindow?.root ?: rootInActiveWindow
        if (isRestrictedScreenOrAction(safetyRoot)) {
            safetyRoot?.recycle()
            postActivity("Blocked: screen reading on a purchase or payment screen")
            onComplete("SCREEN_OBSERVATION_ERROR: Purchase/payment screen detected. ZeroTap will not inspect or interact with it.")
            return
        }
        safetyRoot?.recycle()

        visionBusy = true
        // Android 14+ can capture only the underlying app window, excluding
        // accessibility overlays. Keep the floating controls attached and stable
        // instead of making the bubble disappear on every observation.
        val hideOverlayForCapture = screenshotWindowId == null
        val oldPanel = if (hideOverlayForCapture) panel else null
        val oldParams = if (hideOverlayForCapture) panelLayoutParams else null
        val oldBubble = if (hideOverlayForCapture) bubble else null
        val oldPanelResult = if (hideOverlayForCapture) panelResult else null
        val oldPanelActivityLog = if (hideOverlayForCapture) panelActivityLog else null
        val oldPanelRunSummary = if (hideOverlayForCapture) panelRunSummary else null
        val oldTypeInput = if (hideOverlayForCapture) typeInput else null
        val oldTapInput = if (hideOverlayForCapture) tapInput else null
        if (hideOverlayForCapture) {
            if (oldPanel != null) safeRemoveView(oldPanel)
            if (oldBubble != null) safeRemoveView(oldBubble)
            panel = null
            bubble = null
            bubbleStatus = null
            bubbleStop = null
            panelLayoutParams = null
            panelResult = null
            panelActivityLog = null
            panelRunSummary = null
            typeInput = null
            tapInput = null
        }
        val restoreOverlay: () -> Unit = {
            if (hideOverlayForCapture) {
                if (oldPanel != null && oldParams != null) {
                    panel = oldPanel
                    panelLayoutParams = oldParams
                    panelResult = oldPanelResult
                    panelActivityLog = oldPanelActivityLog
                    panelRunSummary = oldPanelRunSummary
                    typeInput = oldTypeInput
                    tapInput = oldTapInput
                    safeAddView(oldPanel, oldParams)
                } else {
                    showFloatingAssistant()
                }
            }
        }

        requestScreenCapture(object : TakeScreenshotCallback {
            override fun onSuccess(screenshot: ScreenshotResult) {
                var bitmap: Bitmap? = null
                try {
                    val hardware = Bitmap.wrapHardwareBuffer(screenshot.hardwareBuffer, screenshot.colorSpace)
                    try { bitmap = hardware?.copy(Bitmap.Config.ARGB_8888, false) }
                    finally { hardware?.recycle(); screenshot.hardwareBuffer.close() }
                    val source = bitmap ?: throw IllegalStateException("Could not prepare the screen image.")
                    val sourceWidth = source.width
                    val sourceHeight = source.height
                    val maxImageSide = if (VisionPsy2Model.active != null || TurboVisionModel.active != null) 1024f else 1600f
                    val scale = minOf(1f, maxImageSide / maxOf(source.width, source.height).toFloat())
                    val prepared = if (scale < 1f) Bitmap.createScaledBitmap(source,
                        (source.width * scale).toInt().coerceAtLeast(1),
                        (source.height * scale).toInt().coerceAtLeast(1), true) else source
                    if (prepared !== source) source.recycle()
                    val displayMetrics = resources.displayMetrics
                    val screenWidth = if (screenshotIsWindowCapture) displayMetrics.widthPixels else sourceWidth
                    val screenHeight = if (screenshotIsWindowCapture) displayMetrics.heightPixels else sourceHeight
                    val screenshotGrounding = if (
                        observedBlenderScreen && !screenshotAppBounds.isEmpty &&
                        screenshotAppBounds.left >= 0 && screenshotAppBounds.top >= 0 &&
                        screenshotAppBounds.right <= screenWidth && screenshotAppBounds.bottom <= screenHeight
                    ) {
                        BlenderScreenshotGrounding(
                            packageName = observedPackageName.orEmpty(),
                            capturedAtMillis = System.currentTimeMillis(),
                            imageWidth = prepared.width,
                            imageHeight = prepared.height,
                            screenWidth = screenWidth,
                            screenHeight = screenHeight,
                            appLeft = screenshotAppBounds.left,
                            appTop = screenshotAppBounds.top,
                            appRight = screenshotAppBounds.right,
                            appBottom = screenshotAppBounds.bottom,
                            windowCapture = screenshotIsWindowCapture,
                            visualHash = BlenderScreenshotHandoff.visualHash(prepared)
                        )
                    } else null

                    // Free mode uses bundled on-device ML Kit OCR when no local
                    // vision model is installed. The screenshot stays on-device;
                    // ChatGPT receives only the resulting text and explicit limits.
                    if (!hasLocalVision) {
                        // Retain a compressed image only for an immediate Blender-to-ChatGPT visual review.
                        val screenshotJpeg = encodeScreenshotForHandoff(prepared)
                        val ocrImageWidth = prepared.width
                        val ocrImageHeight = prepared.height
                        textRecognizer.process(InputImage.fromBitmap(prepared, 0))
                            .addOnSuccessListener { ocr ->
                                val positionedOcrLines = if (observedBlenderScreen) {
                                    ocr.textBlocks.flatMap { block ->
                                        block.lines.mapNotNull { line ->
                                            normaliseBlenderScreenshotOcrLine(line.text, line.boundingBox, ocrImageWidth, ocrImageHeight)
                                        }
                                    }
                                } else emptyList()
                                val ocrStatus = if (observedBlenderScreen) {
                                    if (positionedOcrLines.isEmpty()) "complete; no positioned text lines detected"
                                    else "complete; ${positionedOcrLines.size} positioned text line(s)"
                                } else "not captured for this non-Blender screen"
                                val visibleText = readVisibleText()
                                val controls = describeInteractiveControls()
                                val report = if (visibleText.startsWith("SAFETY_BLOCKED:") ||
                                    controls.startsWith("SAFETY_BLOCKED:")
                                ) {
                                    "SCREEN_OBSERVATION_ERROR: Purchase/payment screen detected during OCR. No screen content was returned."
                                } else {
                                    buildString {
                                        append(appContext).append("\\n\\n")
                                        append("OCR_ONLY_SCREEN_OBSERVATION (fresh screenshot captured; this text report was produced by local OCR).\\n")
                                        append("OCR TEXT:\\n").append(ocr.text.take(7000)).append("\\n\\n")
                                        append("ACCESSIBILITY TEXT:\\n").append(visibleText.take(5000)).append("\\n\\n")
                                        if (includeControlsInObservation) {
                                            append("VISIBLE CONTROLS:\\n").append(controls.take(4000)).append("\\n\\n")
                                        }
                                        append("LIMITATION: OCR is not pixel-level visual understanding. It cannot verify 3D geometry, material appearance, colours, lighting, shader output, or whether the city looks larger. Do not claim visual success from this report.")
                                    }
                                }
                                mainHandler.post {
                                    visionBusy = false
                                    restoreOverlay()
                                    if (report.startsWith("SCREEN_OBSERVATION_ERROR:")) {
                                        clearPendingBlenderScreenshot()
                                    } else if (observedBlenderScreen && screenshotJpeg != null) {
                                        rememberPendingBlenderScreenshot(screenshotJpeg, observedPackageName, screenshotGrounding, positionedOcrLines, ocrStatus)
                                    }
                                    onComplete(report)
                                }
                            }
                            .addOnFailureListener { error ->
                                mainHandler.post {
                                    visionBusy = false
                                    restoreOverlay()
                                    if (observedBlenderScreen && screenshotJpeg != null) {
                                        rememberPendingBlenderScreenshot(
                                            screenshotJpeg, observedPackageName, screenshotGrounding,
                                            emptyList(), "failed: ${error.localizedMessage ?: "unknown ML Kit error"}"
                                        )
                                    } else clearPendingBlenderScreenshot()
                                    onComplete("SCREEN_OBSERVATION_ERROR: On-device OCR failed: ${error.localizedMessage ?: "unknown error"}. No visual result was verified.")
                                }
                            }
                            .addOnCompleteListener { prepared.recycle() }
                        return
                    }

                    val bytes = encodeScreenshotForHandoff(prepared)
                        ?: throw IllegalStateException("Could not encode the screen image for local analysis.")
                    val ocrImageWidth = prepared.width
                    val ocrImageHeight = prepared.height
                    val blenderOcrTask = if (shouldRunBlenderScreenshotOcr(observedBlenderScreen, hasLocalVision)) {
                        textRecognizer.process(InputImage.fromBitmap(prepared, 0))
                    } else null
                    // ML Kit retains the bitmap until its task completes; local vision uses the encoded JPEG bytes.
                    if (blenderOcrTask != null) blenderOcrTask.addOnCompleteListener { prepared.recycle() }
                    else prepared.recycle()
                    visionExecutor.execute {
                        val description = try {
                            describeScreenWithFallback(
                                visionPsy2Describe = VisionPsy2Model.active?.let { visionPsy2 ->
                                    { visionPsy2.describeScreen(bytes) { isAutomationCurrent(generation) } }
                                },
                                turboDescribe = TurboVisionModel.active?.let { fastVision ->
                                    { fastVision.describeScreen(bytes) }
                                },
                                gemmaDescribe = model?.let { gemma ->
                                    { gemma.describeImage(bytes, "Describe the current Android app screen for ZeroTap autonomous coordination. Read visible text, tabs, dialogs, errors, filenames, editor content and controls. State what appears to be happening and the most useful next visible action. Do not guess.") }
                                }
                            ).description
                        } catch (error: Exception) { "SCREEN_OBSERVATION_ERROR: ${error.localizedMessage ?: "Local screen analysis failed."}" }
                        mainHandler.post {
                            if (!isAutomationCurrent(generation)) {
                                visionBusy = false
                                restoreOverlay()
                                return@post
                            }
                            val accessibilityText = preferredPathVisibleText.orEmpty()
                            val accessibilityControls = preferredPathControls.orEmpty()
                            val finishVisionObservation: (List<BlenderScreenshotOcrLine>, String) -> Unit = { positionedOcrLines, ocrStatus ->
                                if (!isAutomationCurrent(generation)) {
                                    visionBusy = false
                                    restoreOverlay()
                                } else {
                                    visionBusy = false
                                    restoreOverlay()
                                    if (description.startsWith("SCREEN_OBSERVATION_ERROR:")) clearPendingBlenderScreenshot()
                                    else if (observedBlenderScreen) {
                                        rememberPendingBlenderScreenshot(bytes, observedPackageName, screenshotGrounding, positionedOcrLines, ocrStatus)
                                    }
                                    if (accessibilityText.startsWith("SAFETY_BLOCKED:") ||
                                        accessibilityControls.startsWith("SAFETY_BLOCKED:")
                                    ) {
                                        clearPendingBlenderScreenshot()
                                        onComplete("SCREEN_OBSERVATION_ERROR: A purchase or payment screen was detected during screen analysis. No screen content was returned.")
                                    } else {
                                        val combinedDescription = buildString {
                                            append("LOCAL_VISION_SCREEN_OBSERVATION (fresh screenshot captured and processed on-device; the screenshot itself was not sent to ChatGPT).\\n")
                                            append("Vision model fallback order: VisionPsy2, FastVLM Turbo, then Gemma when available. These models provide descriptive evidence only; ChatGPT remains the only task planner.\\n\\n")
                                            append(description.take(7000))
                                            if (accessibilityText.isNotBlank()) {
                                                append("\\n\\nSUPPLEMENTARY ACCESSIBILITY TEXT:\\n")
                                                append(accessibilityText.take(2500))
                                            }
                                            if (accessibilityControls.isNotBlank()) {
                                                append("\\n\\nSUPPLEMENTARY VISIBLE CONTROLS:\\n")
                                                append(accessibilityControls.take(2000))
                                            }
                                        }
                                        onComplete(includeAppScreenContext(appContext, combinedDescription.take(12000)))
                                    }
                                }
                            }
                            if (blenderOcrTask != null) {
                                blenderOcrTask.addOnCompleteListener { ocrTask ->
                                    val ocrResult = if (ocrTask.isSuccessful) {
                                        try { ocrTask.result } catch (_: Exception) { null }
                                    } else null
                                    val positionedOcrLines = if (ocrResult != null && observedBlenderScreen) {
                                        ocrResult.textBlocks.flatMap { block ->
                                            block.lines.mapNotNull { line ->
                                                normaliseBlenderScreenshotOcrLine(line.text, line.boundingBox, ocrImageWidth, ocrImageHeight)
                                            }
                                        }
                                    } else emptyList()
                                    val ocrStatus = when {
                                        !ocrTask.isSuccessful -> "failed: ${ocrTask.exception?.localizedMessage ?: "unknown ML Kit error"}"
                                        positionedOcrLines.isEmpty() -> "complete; no positioned text lines detected"
                                        else -> "complete; ${positionedOcrLines.size} positioned text line(s)"
                                    }
                                    mainHandler.post { finishVisionObservation(positionedOcrLines, ocrStatus) }
                                }
                            } else {
                                finishVisionObservation(emptyList(), "not run for this non-Blender screenshot")
                            }
                        }
                    }
                } catch (error: Exception) {
                    bitmap?.recycle()
                    mainHandler.post {
                        visionBusy = false
                        restoreOverlay()
                        clearPendingBlenderScreenshot()
                        onComplete("SCREEN_OBSERVATION_ERROR: ${error.localizedMessage ?: "Could not analyse the current screen."}")
                    }
                }
            }
            override fun onFailure(errorCode: Int) {
                mainHandler.post {
                    visionBusy = false
                    restoreOverlay()
                    clearPendingBlenderScreenshot()
                    when (errorCode) {
                        SCREEN_CAPTURE_BLOCK_PAYMENT -> {
                            onComplete("SCREEN_OBSERVATION_ERROR: A purchase or payment screen was detected. No screen content was returned.")
                        }
                        SCREEN_CAPTURE_BLOCK_UNVERIFIED -> {
                            onComplete("SCREEN_OBSERVATION_ERROR: Android did not expose a verifiable foreground application window. No screen content was read or sent; bring the target app to the foreground and retry.")
                        }
                        else -> {
                        val visibleText = readVisibleText()
                        val controls = describeInteractiveControls()
                        if (visibleText.startsWith("SAFETY_BLOCKED:") || controls.startsWith("SAFETY_BLOCKED:")) {
                            onComplete("SCREEN_OBSERVATION_ERROR: The active screen became restricted. No screen content was returned.")
                        } else {
                            onComplete(buildString {
                                append(appContext).append("\\n\\n")
                                append("TEXT_ONLY_SCREEN_OBSERVATION (not a screenshot; visual confirmation unavailable).\\n")
                                append("Android screenshot capture failed (code ").append(errorCode).append(").\\n")
                                append("VISIBLE ACCESSIBILITY TEXT:\\n").append(visibleText.take(6000)).append("\\n\\n")
                                append("VISIBLE CONTROLS AND BOUNDS:\\n").append(controls.take(5000)).append("\\n\\n")
                                append("LIMITATION: This text-only fallback cannot confirm Godot canvas rendering, colours, materials, model appearance, or other pixels. Do not claim a visual result was verified.")
                            })
                        }
                        }
                    }
                }
            }
        }, screenshotWindowId)
    }

    private fun isBlenderPackage(packageName: String?): Boolean {
        if (packageName.isNullOrBlank()) return false
        return try {
            val appInfo = packageManager.getApplicationInfo(packageName, 0)
            packageManager.getApplicationLabel(appInfo).toString().contains("Blender", ignoreCase = true)
        } catch (_: Exception) {
            false
        }
    }

    private fun encodeScreenshotForHandoff(bitmap: Bitmap): ByteArray? {
        return try {
            val bytes = ByteArrayOutputStream().use { output ->
                if (!bitmap.compress(Bitmap.CompressFormat.JPEG, 86, output)) return null
                output.toByteArray()
            }
            bytes.takeIf { it.isNotEmpty() && it.size <= 6 * 1024 * 1024 }
        } catch (_: Exception) {
            null
        }
    }

    private fun rememberPendingBlenderScreenshot(
        jpeg: ByteArray,
        packageName: String?,
        grounding: BlenderScreenshotGrounding?,
        ocrLines: List<BlenderScreenshotOcrLine> = emptyList(),
        ocrStatus: String = "unavailable"
    ) {
        if (jpeg.isEmpty() || jpeg.size > 6 * 1024 * 1024 ||
            !isBlenderPackage(packageName) ||
            grounding == null ||
            !isExpectedForegroundPackage(currentForegroundApplicationPackageName(), packageName)
        ) {
            clearPendingBlenderScreenshot()
            return
        }
        pendingBlenderScreenshotJpeg = jpeg
        pendingBlenderScreenshotCapturedAtMillis = grounding.capturedAtMillis
        pendingBlenderScreenshotPackageName = packageName
        pendingBlenderScreenshotGrounding = grounding
        pendingBlenderScreenshotOcrLines = ocrLines.toList()
        pendingBlenderScreenshotOcrStatus = ocrStatus
        postActivity("Fresh Blender screenshot and ML Kit OCR are ready for the next ChatGPT visual-review handoff.")
    }

    private fun clearPendingBlenderScreenshot() {
        pendingBlenderScreenshotJpeg = null
        pendingBlenderScreenshotCapturedAtMillis = 0L
        pendingBlenderScreenshotPackageName = null
        pendingBlenderScreenshotGrounding = null
        pendingBlenderScreenshotOcrLines = emptyList()
        pendingBlenderScreenshotOcrStatus = "unavailable"
    }

    /** Return frame data only when its screenshot JPEG is still eligible for the next GPT attachment. */
    internal fun pendingBlenderScreenshotGroundingForCurrentApp(): BlenderScreenshotGrounding? {
        val frame = pendingBlenderScreenshotGrounding ?: return null
        val jpeg = pendingBlenderScreenshotJpeg ?: return null
        val foreground = currentForegroundApplicationPackageName()
        val now = System.currentTimeMillis()
        return frame.takeIf {
            isBlenderPackage(foreground) &&
                BlenderScreenshotHandoff.isFreshForSameForegroundApp(
                    capturedPackageName = pendingBlenderScreenshotPackageName,
                    foregroundPackageName = foreground,
                    capturedAtMillis = pendingBlenderScreenshotCapturedAtMillis,
                    nowMillis = now,
                    imageSizeBytes = jpeg.size
                ) &&
                it.isFreshForForegroundApp(foreground, now)
        }
    }

    /** OCR is exposed only while the matching Blender screenshot remains fresh for the foreground app. */
    internal fun pendingBlenderScreenshotOcrSnapshotForCurrentApp(): BlenderScreenshotOcrSnapshot? {
        if (pendingBlenderScreenshotGroundingForCurrentApp() == null) return null
        return BlenderScreenshotOcrSnapshot(
            lines = pendingBlenderScreenshotOcrLines.toList(),
            status = pendingBlenderScreenshotOcrStatus
        )
    }

    private fun prepareScreenshotForChatGpt(
        appPackageName: String,
        jpeg: ByteArray
    ): SharedScreenshotHandle? {
        if (jpeg.isEmpty() || jpeg.size > 6 * 1024 * 1024) return null
        var file: File? = null
        return try {
            val directory = File(cacheDir, "zerotap-shares")
            if (!directory.exists() && !directory.mkdirs()) return null
            file = File.createTempFile("blender_screen_", ".jpg", directory)
            file.writeBytes(jpeg)
            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
            grantUriPermission(appPackageName, uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
            chatGptSharedScreenshotFile = file
            chatGptSharedScreenshotUri = uri
            SharedScreenshotHandle(file, uri)
        } catch (_: Exception) {
            file?.delete()
            null
        }
    }

    private fun clearChatGptSharedScreenshot() {
        chatGptSharedScreenshotUri?.let { uri ->
            try {
                revokeUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
            } catch (_: Exception) { }
        }
        chatGptSharedScreenshotFile?.delete()
        chatGptSharedScreenshotFile = null
        chatGptSharedScreenshotUri = null
    }

    private fun promptForAttachedScreenshot(prompt: String): String {
        val visuallyAwarePrompt = prompt
            .replace(
                "You receive a text report, never the screenshot image.",
                "You receive the text report AND an actual screenshot image attached from the current Blender app. Inspect the attached pixels directly."
            )
            .replace(
                "For OCR_ONLY or TEXT_ONLY reports, you can use recognised text and accessible control labels only. You cannot see the pixels, icons, colours, 3D geometry, materials, lighting or viewport appearance.",
                "OCR_ONLY/TEXT_ONLY describes the accompanying text report only; the attached screenshot remains available for direct visual review of pixels, icons, colours, geometry, materials, lighting and viewport appearance."
            )
            .replace(
                "image was not sent to ChatGPT",
                "image is attached to ChatGPT for direct visual review"
            )
        return visuallyAwarePrompt + "\\n\\nVISUAL EVIDENCE: A fresh JPEG screenshot captured from Blender is attached to this message. Review the image itself before recommending the next action or judging asset quality. If the attachment is not visible in the conversation, explicitly say that visual review was unavailable; never pretend to have seen it."
    }

    private fun requestScreenCapture(callback: TakeScreenshotCallback, accessibilityWindowId: Int? = null) {
        // AccessibilityService.takeScreenshot is available only from Android 11 / API 30.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            mainHandler.post { callback.onFailure(-3) }
            return
        }
        // All manual and autonomous screenshot paths pass through this guard.
        val blockCode = foregroundScreenCaptureBlockCode()
        if (blockCode != null) {
            mainHandler.post { callback.onFailure(blockCode) }
            return
        }
        try {
            if (Build.VERSION.SDK_INT >= 34 && accessibilityWindowId != null) {
                takeScreenshotOfWindow(accessibilityWindowId, mainExecutor, callback)
            } else {
                takeScreenshot(Display.DEFAULT_DISPLAY, mainExecutor, callback)
            }
        } catch (_: Exception) {
            // Normalise synchronous platform exceptions into the same callback
            // path used for asynchronous screenshot failures.
            mainHandler.post {
                try { callback.onFailure(-1) } catch (_: Exception) { }
            }
        }
    }

    private fun restorePanelAfterCapture(view: LinearLayout?, params: WindowManager.LayoutParams?) {
        if (view != null && params != null && panel === view && view.parent == null) {
            safeAddView(view, params)
        }
    }

    fun readVisibleText(): String {
        val appWindow = windows.firstOrNull {
            it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION && it.isActive
        } ?: windows.firstOrNull { it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION }
        val root = appWindow?.root ?: rootInActiveWindow
            ?: return "No accessible screen content. Open the target app and try again."
        try {
            if (isRestrictedScreenOrAction(root)) {
                postActivity("Blocked: screen reading on a purchase or payment screen")
                return "SAFETY_BLOCKED: Purchase/payment screen detected. Screen content was not read."
            }
            val lines = linkedSetOf<String>()
            fun walk(node: AccessibilityNodeInfo?) {
                if (node == null || lines.size >= 250) return
                // Never include the contents of editable fields in a screen
                // report; labels/hints are sufficient to describe their purpose.
                if (!node.isEditable) {
                    val value = node.text?.toString()?.trim().orEmpty()
                    if (value.isNotEmpty()) lines.add(value)
                }
                val description = node.contentDescription?.toString()?.trim().orEmpty()
                if (description.isNotEmpty()) lines.add(description)
                if (node.isEditable) {
                    val hint = node.hintText?.toString()?.trim().orEmpty()
                    if (hint.isNotEmpty()) lines.add(hint)
                }
                val childCount = node.childCount
                for (index in 0 until childCount) {
                    if (lines.size >= 250) break
                    val child = node.getChild(index) ?: continue
                    try {
                        walk(child)
                    } finally {
                        child.recycle()
                    }
                }
            }
            walk(root)
            return lines.joinToString("\n").ifBlank {
                "No readable text exposed by this app. Custom-rendered content may need local screenshot/OCR analysis."
            }
        } finally {
            root.recycle()
        }
    }

    /**
     * Describes visible controls without returning editable-field contents. Bounds
     * are Android screen pixels and can be used to plan precise taps and swipes.
     */
    fun describeInteractiveControls(maxControls: Int = 80): String {
        val root = windows.firstOrNull {
            it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION && it.isActive
        }?.root ?: windows.firstOrNull {
            it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION
        }?.root ?: rootInActiveWindow
            ?: return "No accessible app screen."
        if (isRestrictedScreenOrAction(root)) {
            root.recycle()
            postActivity("Blocked: control inspection on a purchase or payment screen")
            return "SAFETY_BLOCKED: purchase/payment screen."
        }
        val controls = mutableListOf<String>()
        var visited = 0
        fun visit(node: AccessibilityNodeInfo?) {
            if (node == null || visited >= 500 || controls.size >= maxControls.coerceIn(1, 120)) return
            if (!node.isVisibleToUser) return
            visited++
            if (node.isClickable || node.isScrollable || node.isEditable) {
                val bounds = Rect()
                node.getBoundsInScreen(bounds)
                if (!bounds.isEmpty && bounds.width() > 1 && bounds.height() > 1) {
                    val label = if (node.isEditable) {
                        listOf(node.hintText?.toString(), node.contentDescription?.toString())
                            .filterNotNull().firstOrNull { it.isNotBlank() } ?: "editable field"
                    } else {
                        listOf(node.text?.toString(), node.contentDescription?.toString(), node.viewIdResourceName)
                            .filterNotNull().firstOrNull { it.isNotBlank() } ?: "unlabelled control"
                    }
                    controls.add(
                        formatVisibleControlSnapshotRow(
                            controls.size + 1,
                            safeOverlayText(label, 64),
                            bounds.left, bounds.top, bounds.right, bounds.bottom,
                            node.isClickable, node.isScrollable, node.isEditable,
                            node.isFocused, node.isEnabled
                        )
                    )
                }
            }
            for (index in 0 until node.childCount) {
                val child = node.getChild(index) ?: continue
                visit(child)
                child.recycle()
                if (controls.size >= maxControls.coerceIn(1, 120)) break
            }
        }
        visit(root)
        root.recycle()
        return controls.joinToString("\n").ifBlank {
            "No labelled interactive controls exposed. Use screenshot/OCR to inspect the app canvas before planning a coordinate gesture."
        }
    }

    /**
     * Activates one numbered control only when the live accessibility list still
     * exactly matches the list supplied to GPT. IDs never outlive their observation.
     */
    fun clickVisibleControlById(
        controlId: Int,
        expectedPackageName: String?,
        expectedControlsSnapshot: String?
    ): Boolean {
        if (visualActionsStopped.get() || controlId !in 1..80 ||
            expectedPackageName.isNullOrBlank() || expectedControlsSnapshot.isNullOrBlank()
        ) {
            postActivity("Control ID rejected: missing or invalid observation")
            return false
        }
        val activeWindow = windows.firstOrNull {
            it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION && it.isActive
        } ?: run {
            postActivity("Control ID rejected: no active application window")
            return false
        }
        val root = activeWindow.root ?: return false
        val controlLines = mutableListOf<String>()
        var visited = 0
        var selectedLabel = ""
        var selectedTarget: AccessibilityNodeInfo? = null

        fun clickableAncestor(start: AccessibilityNodeInfo): AccessibilityNodeInfo? {
            var current: AccessibilityNodeInfo? = AccessibilityNodeInfo.obtain(start)
            while (current != null) {
                if (current.isClickable && current.isEnabled && current.isVisibleToUser) return current
                val parent = current.parent
                current.recycle()
                current = parent
            }
            return null
        }

        try {
            val activePackage = root.packageName?.toString()
            if (!isExpectedForegroundPackage(activePackage, expectedPackageName)) {
                postActivity("Control ID rejected: foreground app changed")
                return false
            }
            if (isRestrictedScreenOrAction(root)) {
                postActivity("Control ID blocked by the purchase/payment safety policy")
                return false
            }

            fun visit(node: AccessibilityNodeInfo?) {
                if (node == null || visited >= 500 || controlLines.size >= 80 || !node.isVisibleToUser) return
                visited++
                if (node.isClickable || node.isScrollable || node.isEditable) {
                    val bounds = Rect()
                    node.getBoundsInScreen(bounds)
                    if (!bounds.isEmpty && bounds.width() > 1 && bounds.height() > 1) {
                        val label = if (node.isEditable) {
                            listOf(node.hintText?.toString(), node.contentDescription?.toString())
                                .filterNotNull().firstOrNull { it.isNotBlank() } ?: "editable field"
                        } else {
                            listOf(node.text?.toString(), node.contentDescription?.toString(), node.viewIdResourceName)
                                .filterNotNull().firstOrNull { it.isNotBlank() } ?: "unlabelled control"
                        }
                        controlLines.add(
                            formatVisibleControlSnapshotRow(
                                controlLines.size + 1,
                                safeOverlayText(label, 64),
                                bounds.left, bounds.top, bounds.right, bounds.bottom,
                                node.isClickable, node.isScrollable, node.isEditable,
                                node.isFocused, node.isEnabled
                            )
                        )
                        if (controlLines.size == controlId) {
                            selectedLabel = label
                            if (node.isClickable || node.isEditable) selectedTarget = clickableAncestor(node)
                        }
                    }
                }
                for (index in 0 until node.childCount) {
                    val child = node.getChild(index) ?: continue
                    try {
                        visit(child)
                    } finally {
                        child.recycle()
                    }
                    if (visited >= 500 || controlLines.size >= 80) break
                }
            }
            visit(root)

            val liveSnapshot = controlLines.joinToString("\n").ifBlank {
                "No labelled interactive controls exposed. Use screenshot/OCR to inspect the app canvas before planning a coordinate gesture."
            }
            if (liveSnapshot != expectedControlsSnapshot) {
                postActivity("Control ID rejected: visible controls changed after GPT observation")
                return false
            }
            val target = selectedTarget
            if (target == null) {
                postActivity("Control ID rejected: selected row is not an enabled clickable control")
                return false
            }
            if (isZeroTapSelfRunControl(activePackage.orEmpty(), selectedLabel) ||
                ZeroTapSafetyPolicy.isRestrictedAction(selectedLabel) ||
                isRestrictedScreenOrAction(root, selectedLabel)
            ) {
                postActivity("Control ID blocked by ZeroTap safety policy")
                return false
            }
            val clicked = target.performAction(AccessibilityNodeInfo.ACTION_CLICK)
            postActivity(if (clicked) "Numbered visible control activated" else "Numbered visible control activation failed")
            return clicked
        } finally {
            selectedTarget?.recycle()
            root.recycle()
        }
    }

    /**
     * Atomic text-entry path for apps whose search/input surface is opened by a
     * clickable control. The tap is bound to the exact GPT-observed snapshot;
     * after the tap, focus is reacquired from the live target app window and
     * passed through the same independent text-entry safety checks as type_text.
     */
    fun clickVisibleControlAndTypeText(
        controlId: Int,
        expectedPackageName: String,
        expectedControlsSnapshot: String,
        value: String,
        submitAfterEntry: Boolean = false,
        onComplete: (Boolean, Boolean) -> Unit
    ) {
        if (value.isBlank() || value.length > 2000) {
            postActivity("Tap-and-type blocked: requested text was empty or too long")
            onComplete(false, false)
            return
        }
        if (!hasClickableEnabledControlInSnapshot(expectedControlsSnapshot, controlId)) {
            postActivity("Tap-and-type blocked: target was not a clickable enabled row in GPT's exact snapshot")
            onComplete(false, false)
            return
        }
        val clicked = clickVisibleControlById(controlId, expectedPackageName, expectedControlsSnapshot)
        if (!clicked) {
            postActivity("Tap-and-type stopped: observed control was not activated")
            onComplete(false, false)
            return
        }
        // Allow the app to reveal its editor and deliver its accessibility focus event.
        mainHandler.postDelayed({
            val entered = typeIntoFocusedField(value, expectedPackageName)
            if (!entered) {
                onComplete(false, false)
                return@postDelayed
            }
            val submitted = if (submitAfterEntry) submitImeActionOnFocusedField(expectedPackageName) else false
            onComplete(true, submitted)
        }, 450L)
    }

    /** Reacquire and revalidate the live text target before IME Enter/Search. */
    private fun submitImeActionOnFocusedField(expectedPackageName: String): Boolean {
        if (visualActionsStopped.get()) {
            postActivity("IME submission blocked: ZeroTap is stopped")
            return false
        }
        if (android.os.Build.VERSION.SDK_INT < android.os.Build.VERSION_CODES.R) {
            postActivity("IME submission unavailable below Android API 30")
            return false
        }
        val activeWindow = windows.firstOrNull {
            it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION && it.isActive
        } ?: run {
            postActivity("IME submission blocked: no active application window")
            return false
        }
        val root = activeWindow.root ?: return false
        val actualPackage = root.packageName?.toString()
        if (!actualPackage.equals(expectedPackageName, ignoreCase = true)) {
            postActivity("IME submission blocked: foreground app changed")
            root.recycle()
            return false
        }
        if (isRestrictedScreenOrAction(root)) {
            postActivity("IME submission blocked by purchase/payment safety policy")
            root.recycle()
            return false
        }
        val focused = root.findFocus(AccessibilityNodeInfo.FOCUS_INPUT)
        if (focused == null) {
            postActivity("IME submission blocked: no currently focused field")
            root.recycle()
            return false
        }
        val bounds = Rect()
        focused.getBoundsInScreen(bounds)
        val validTarget = ZeroTapSafetyPolicy.isSafeFocusedEditableTarget(
            isEditable = focused.isEditable,
            isEnabled = focused.isEnabled,
            isVisibleToUser = focused.isVisibleToUser,
            isFocused = focused.isFocused,
            hasUsableBounds = !bounds.isEmpty && bounds.width() > 1 && bounds.height() > 1
        )
        val fieldDescription = listOf(
            focused.text?.toString().orEmpty(),
            focused.contentDescription?.toString().orEmpty(),
            focused.viewIdResourceName.orEmpty(),
            focused.hintText?.toString().orEmpty()
        ).joinToString(" ")
        if (!validTarget || isSensitiveZeroTapTextEntry(focused.isPassword, fieldDescription)) {
            postActivity("IME submission blocked: field is not a safe focused text target")
            focused.recycle()
            root.recycle()
            return false
        }
        val imeAction = AccessibilityNodeInfo.AccessibilityAction.ACTION_IME_ENTER
        val actionAvailable = focused.actionList.any { it.id == imeAction.id }
        val accepted = actionAvailable && focused.performAction(imeAction.id)
        focused.recycle()
        root.recycle()
        postActivity(if (accepted) "IME Enter/Search action accepted" else "IME Enter/Search action unavailable or rejected")
        return accepted
    }

    private fun clickVisibleTextInCurrentApp(label: String): Boolean {
        val expectedPackage = currentForegroundApplicationPackageName() ?: return false
        return clickVisibleText(label, expectedPackage)
    }

    fun clickVisibleText(label: String, expectedPackageName: String? = null): Boolean {
        if (visualActionsStopped.get() || label.isBlank() || expectedPackageName.isNullOrBlank()) {
            postActivity("Control tap rejected: expected foreground app was not identified")
            return false
        }

        // Never fall back to an arbitrary application or input-method window.
        // The live foreground package must match the package seen by the planner.
        val activeWindow = windows.firstOrNull {
            it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION && it.isActive
        } ?: run {
            postActivity("Control tap rejected: no active application window")
            return false
        }
        val root = activeWindow.root ?: return false
        val targets = linkedMapOf<String, AccessibilityNodeInfo>()
        var clicked = false
        var rejectionReason = "not found"

        try {
            val activePackage = root.packageName?.toString()
            if (!isExpectedForegroundPackage(activePackage, expectedPackageName)) {
                rejectionReason = "foreground app changed since observation"
                postActivity("Control tap rejected: $rejectionReason")
                return false
            }
            if (isZeroTapSelfRunControl(activePackage.orEmpty(), label)) {
                rejectionReason = "ZeroTap self Run control is not a valid external target"
                postActivity("Control tap rejected: $rejectionReason")
                return false
            }
            if (isRestrictedScreenOrAction(root, label)) {
                rejectionReason = "purchase or payment action is restricted"
                postActivity("Blocked: purchase and payment actions are not allowed")
                return false
            }

            fun clickableAncestor(start: AccessibilityNodeInfo): AccessibilityNodeInfo? {
                var current: AccessibilityNodeInfo? = AccessibilityNodeInfo.obtain(start)
                while (current != null) {
                    if (current.isClickable && current.isEnabled && current.isVisibleToUser) {
                        return current
                    }
                    val parent = current.parent
                    current.recycle()
                    current = parent
                }
                return null
            }

            var visited = 0
            fun visit(node: AccessibilityNodeInfo?) {
                if (node == null || visited >= 500 || !node.isVisibleToUser) return
                visited++
                val exactLabelFound =
                    isExactVisibleControlLabelMatch(label, node.text?.toString()) ||
                    isExactVisibleControlLabelMatch(label, node.contentDescription?.toString()) ||
                    isExactVisibleControlLabelMatch(label, node.viewIdResourceName)

                if (exactLabelFound) {
                    val target = clickableAncestor(node)
                    if (target != null) {
                        val bounds = Rect()
                        target.getBoundsInScreen(bounds)
                        if (bounds.isEmpty || bounds.width() < 2 || bounds.height() < 2) {
                            target.recycle()
                        } else {
                            // Descendant text and its clickable parent often expose the
                            // same control. Collapse those copies, but keep separate
                            // controls distinct so ambiguous labels fail closed.
                            val key = listOf(
                                target.packageName?.toString().orEmpty(),
                                target.className?.toString().orEmpty(),
                                target.viewIdResourceName.orEmpty(),
                                bounds.left.toString(),
                                bounds.top.toString(),
                                bounds.right.toString(),
                                bounds.bottom.toString()
                            ).joinToString("|")
                            if (targets.containsKey(key)) target.recycle() else targets[key] = target
                        }
                    }
                }

                for (index in 0 until node.childCount) {
                    val child = node.getChild(index) ?: continue
                    try {
                        visit(child)
                    } finally {
                        child.recycle()
                    }
                    if (visited >= 500) break
                }
            }

            visit(root)
            val selectedKey = uniqueVisibleControlTargetKey(targets.keys.toList())
            if (selectedKey == null) {
                rejectionReason = if (targets.isEmpty()) "no exact enabled visible control matched" else
                    "more than one exact clickable control matched"
                postActivity("Control tap rejected: $rejectionReason")
                return false
            }

            val target = targets.remove(selectedKey) ?: return false
            try {
                clicked = try {
                    target.performAction(AccessibilityNodeInfo.ACTION_CLICK)
                } catch (_: Exception) {
                    false
                }
            } finally {
                target.recycle()
            }
        } finally {
            targets.values.forEach { it.recycle() }
            root.recycle()
        }

        postActivity(if (clicked) "Exact control tap dispatched" else "Exact control activation failed; no successful tap claimed")
        return clicked
    }
    /**
     * Legacy synchronous adapter. Android's dispatch return means accepted,
     * not completed; callers must use fresh screenshot evidence for the result.
     */
    fun tapAt(x: Float, y: Float, expectedPackageName: String? = null): Boolean {
        var accepted = false
        dispatchVisualTap(x, y, expectedPackageName) { result ->
            if (result == VisualTapResult.Dispatched) accepted = true
        }
        return accepted
    }


    /**
     * Re-arm visual gestures only while an explicitly user-started autonomous
     * task is active. Stop cannot be undone by a model reply.
     */
    fun armVisualActions(): Boolean {
        if (!autonomousRunActive) return false
        visualActionsStopped.set(false)
        return true
    }

    /** Package owning the currently active application accessibility window. */
    internal fun activeVisualPackage(): String? {
        val root = windows.firstOrNull {
            it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION &&
                it.isActive
        }?.root ?: rootInActiveWindow ?: return null
        return try {
            root.packageName?.toString()
        } finally {
            root.recycle()
        }
    }

    /** Current visual-agent action gate. Disarmed by Stop, interruption and teardown. */
    fun areVisualActionsStopped(): Boolean = visualActionsStopped.get()

    /**
     * Capture safety gate used by AccessibilityScreenshotCapture.
     * A missing/unverifiable or purchase/payment screen is a hard denial.
     */
    internal fun isVisualCaptureAllowed(): Boolean = !isForegroundScreenRestricted()

    sealed class VisualTapResult {
        data object Dispatched : VisualTapResult()
        data object Completed : VisualTapResult()
        data object Cancelled : VisualTapResult()
        data object Stopped : VisualTapResult()
        data object Rejected : VisualTapResult()
        data class Failed(val reason: String) : VisualTapResult()
    }

    /**
     * Dispatch exactly one coordinate tap after active-window, bounds and
     * existing purchase/payment checks. A true dispatch is not visual proof.
     */
    fun dispatchVisualTap(
        x: Float,
        y: Float,
        expectedPackageName: String? = null,
        callback: (VisualTapResult) -> Unit
    ) {
        if (visualActionsStopped.get()) {
            callback(VisualTapResult.Stopped)
            return
        }
        if (!visualGestureInFlight.compareAndSet(false, true)) {
            callback(VisualTapResult.Rejected)
            return
        }
        if (!x.isFinite() || !y.isFinite()) {
            visualGestureInFlight.set(false)
            callback(VisualTapResult.Rejected)
            return
        }

        val activeWindow = windows.firstOrNull {
            it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION &&
                it.isActive
        }
        val root = activeWindow?.root
        if (root == null) {
            visualGestureInFlight.set(false)
            callback(VisualTapResult.Failed("No active application window is available."))
            return
        }

        val bounds = Rect()
        try {
            val activePackage = root.packageName?.toString()
            if (!expectedPackageName.isNullOrBlank() &&
                !activePackage.equals(expectedPackageName, ignoreCase = true)
            ) {
                visualGestureInFlight.set(false)
                callback(VisualTapResult.Rejected)
                return
            }
            if (isRestrictedScreenOrAction(root)) {
                visualGestureInFlight.set(false)
                callback(VisualTapResult.Rejected)
                return
            }
            root.getBoundsInScreen(bounds)
            if (bounds.isEmpty || !bounds.contains(x.toInt(), y.toInt())) {
                visualGestureInFlight.set(false)
                callback(VisualTapResult.Rejected)
                return
            }
        } finally {
            root.recycle()
        }

        // Stop can arrive while the window/safety checks are running.
        if (visualActionsStopped.get()) {
            visualGestureInFlight.set(false)
            callback(VisualTapResult.Stopped)
            return
        }

        val path = Path().apply {
            moveTo(x, y)
            lineTo(x + 0.5f, y + 0.5f)
        }
        val gesture = GestureDescription.Builder()
            .addStroke(GestureDescription.StrokeDescription(path, 0L, 80L))
            .build()

        val accepted = try {
            dispatchGesture(
                gesture,
                object : GestureResultCallback() {
                    override fun onCompleted(
                        gestureDescription: GestureDescription?
                    ) {
                        visualGestureInFlight.set(false)
                        // Completion is a device-level fact, not proof of a Godot visual result.
                        callback(VisualTapResult.Completed)
                    }

                    override fun onCancelled(
                        gestureDescription: GestureDescription?
                    ) {
                        visualGestureInFlight.set(false)
                        callback(VisualTapResult.Cancelled)
                    }
                },
                mainHandler
            )
        } catch (error: Exception) {
            visualGestureInFlight.set(false)
            callback(
                VisualTapResult.Failed(
                    error.localizedMessage ?: "Android gesture dispatch failed."
                )
            )
            false
        }

        if (accepted) {
            // This event means Android accepted the gesture request, not that
            // the gesture completed or that Godot rendered the expected result.
            callback(VisualTapResult.Dispatched)
        } else {
            visualGestureInFlight.set(false)
            callback(
                VisualTapResult.Failed("Android rejected the gesture dispatch.")
            )
        }
    }

    private fun rememberFocusedInput() {
        focusedTargetInput?.recycle()
        focusedTargetInput = null
        val appRoot = windows.firstOrNull {
            it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION
        }?.root ?: rootInActiveWindow
        var focused: AccessibilityNodeInfo? = null
        try {
            focused = appRoot?.findFocus(AccessibilityNodeInfo.FOCUS_INPUT)
            if (focused != null) focusedTargetInput = AccessibilityNodeInfo.obtain(focused)
        } finally {
            focused?.recycle()
            appRoot?.recycle()
        }
    }

    fun typeIntoFocusedField(value: String, expectedPackageName: String? = null): Boolean {
        if (value.isEmpty() || value.length > 2000) {
            postActivity("Text entry blocked: requested text was empty or too long")
            return false
        }
        if (visualActionsStopped.get()) {
            postActivity("Text entry blocked: ZeroTap is stopped")
            return false
        }
        // Only use the active application window. Never select an arbitrary editable
        // node or move focus: this could type into search, billing, or another app's field.
        val activeWindow = windows.firstOrNull {
            it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION && it.isActive
        } ?: run {
            postActivity("Text entry blocked: no active application window")
            return false
        }
        val root = activeWindow.root ?: return false
        val actualPackage = root.packageName?.toString()
        if (!expectedPackageName.isNullOrBlank() &&
            !actualPackage.equals(expectedPackageName, ignoreCase = true)
        ) {
            postActivity("Text entry blocked: the foreground app changed after observation")
            root.recycle()
            return false
        }
        // Do not enter text on checkout/payment screens, even when a task prompt asks.
        if (isRestrictedScreenOrAction(root)) {
            postActivity("Blocked: text entry on a purchase or payment screen")
            root.recycle()
            return false
        }
        val focused = root.findFocus(AccessibilityNodeInfo.FOCUS_INPUT)
        if (focused == null) {
            postActivity("Text entry blocked: no currently focused field")
            root.recycle()
            return false
        }
        val bounds = Rect()
        focused.getBoundsInScreen(bounds)
        val validTarget = ZeroTapSafetyPolicy.isSafeFocusedEditableTarget(
            isEditable = focused.isEditable,
            isEnabled = focused.isEnabled,
            isVisibleToUser = focused.isVisibleToUser,
            isFocused = focused.isFocused,
            hasUsableBounds = !bounds.isEmpty && bounds.width() > 1 && bounds.height() > 1
        )
        if (!validTarget) {
            postActivity("Text entry blocked: focused field is not a visible, enabled text field")
            focused.recycle()
            root.recycle()
            return false
        }
        val target = AccessibilityNodeInfo.obtain(focused)
        focused.recycle()
        val fieldDescription = listOf(
            target.text?.toString().orEmpty(),
            target.contentDescription?.toString().orEmpty(),
            target.viewIdResourceName.orEmpty(),
            target.hintText?.toString().orEmpty()
        ).joinToString(" ")
        if (isSensitiveZeroTapTextEntry(target.isPassword, fieldDescription)) {
            postActivity("Blocked: password, credential, payment or sensitive field")
            target.recycle()
            root.recycle()
            return false
        }
        val args = Bundle().apply {
            putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, value)
        }
        val success = target.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, args)
        target.recycle()
        root.recycle()
        if (success) {
            focusedTargetInput?.recycle()
            focusedTargetInput = null
            postActivity("Text entered; content hidden")
        } else {
            postActivity("Text entry failed")
        }
        return success
    }
    /** Controlled coordinate swipe; duration is bounded to avoid accidental long holds. */
    fun swipe(
        startX: Float,
        startY: Float,
        endX: Float,
        endY: Float,
        durationMs: Long = 350L,
        expectedPackageName: String? = null
    ): Boolean {
        if (visualActionsStopped.get()) return false
        if (listOf(startX, startY, endX, endY).any { !it.isFinite() }) return false
        if (isForegroundScreenRestricted()) return false
        val activeWindow = windows.firstOrNull {
            it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_APPLICATION && it.isActive
        } ?: return false
        val root = activeWindow.root ?: return false
        val actualPackage = root.packageName?.toString()
        if (!expectedPackageName.isNullOrBlank() &&
            !actualPackage.equals(expectedPackageName, ignoreCase = true)
        ) {
            root.recycle()
            postActivity("Swipe rejected: the foreground app changed after observation")
            return false
        }
        val bounds = Rect()
        root.getBoundsInScreen(bounds)
        root.recycle()
        if (bounds.isEmpty ||
            !bounds.contains(startX.toInt(), startY.toInt()) ||
            !bounds.contains(endX.toInt(), endY.toInt())
        ) {
            postActivity("Swipe rejected: path must stay inside the active app window")
            return false
        }
        val duration = durationMs.coerceIn(120L, 1200L)
        val path = Path().apply {
            moveTo(startX, startY)
            lineTo(endX, endY)
        }
        val gesture = GestureDescription.Builder()
            .addStroke(GestureDescription.StrokeDescription(path, 0, duration))
            .build()
        val dispatched = try { dispatchGesture(gesture, null, null) } catch (_: Exception) { false }
        postActivity(if (dispatched) "Swipe gesture dispatched" else "Swipe gesture failed")
        return dispatched
    }

    override fun onDestroy() {
        visualActionsStopped.set(true)
        automationGate.stop()
        autonomousRunActive = false
        chatGptActive = false
        mainHandler.removeCallbacks(chatGptPollRunnable)
        panel?.let { safeRemoveView(it) }
        bubble?.let { safeRemoveView(it) }
        focusedTargetInput?.recycle()
        focusedTargetInput = null
        clearPendingBlenderScreenshot()
        clearChatGptSharedScreenshot()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) textRecognizer.close()
        visionExecutor.shutdownNow()
        groqExecutor.shutdownNow()
        panel = null
        panelActivityLog = null
        panelRunSummary = null
        bubble = null
        bubbleStatus = null
        bubbleStop = null
        panelLayoutParams = null
        if (instance === this) instance = null
        super.onDestroy()
    }

    companion object {
        @Volatile var instance: ZeroTapAccessibilityService? = null
            private set
    }
}
