package com.originalstudio.zerotapai

/**
 * Null-safe adapters for MainActivity's nullable accessibility-service binding.
 *
 * The binding can be cleared while ZeroTap is navigating between apps. Keep
 * those cases explicit: a missing service must never be treated as a
 * successful app launch or a submitted ChatGPT/Gemini request.
 */
internal fun ZeroTapAccessibilityService?.delegateToGemini(
    prompt: String,
    callback: (String) -> Unit
) {
    val activeService = this
    if (activeService == null) {
        callback("ZEROTAP_ERROR: Accessibility service disconnected before the Gemini handoff. No app action was attempted.")
        return
    }
    activeService.delegateToGemini(prompt, callback)
}

internal fun ZeroTapAccessibilityService?.delegateToChatGpt(
    prompt: String,
    callback: (String) -> Unit
) {
    val activeService = this
    if (activeService == null) {
        callback("ZEROTAP_ERROR: Accessibility service disconnected before the ChatGPT handoff. No app action was attempted.")
        return
    }
    activeService.delegateToChatGpt(prompt, callback)
}

internal fun ZeroTapAccessibilityService?.isAppInForeground(appName: String): Boolean =
    this?.let { activeService -> activeService.isAppInForeground(appName) } ?: false

internal fun ZeroTapAccessibilityService?.openAppByLabel(appName: String): Boolean =
    this?.let { activeService -> activeService.openAppByLabel(appName) } ?: false
