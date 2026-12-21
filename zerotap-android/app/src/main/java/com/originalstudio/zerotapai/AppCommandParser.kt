package com.originalstudio.zerotapai

/** Extracts an app label from a basic ZeroTap launch command, independent of command casing. */
internal fun extractAppLabelFromCommand(raw: String): String? {
    val text = raw.trim()
    val prefixLength = when {
        text.startsWith("open ", ignoreCase = true) -> "open ".length
        text.startsWith("switch to ", ignoreCase = true) -> "switch to ".length
        else -> return null
    }
    return text.substring(prefixLength).trim().takeIf { it.isNotEmpty() }
}

/**
 * Explicit app-launch tasks may only be marked complete when a fresh screen
 * observation reports the package resolved from the requested installed app.
 * Non-launch tasks retain their normal REPORT completion path.
 */
internal fun isExplicitAppLaunchReportVerified(
    rawTask: String,
    expectedPackageName: String?,
    observedPackageName: String?
): Boolean {
    if (extractAppLabelFromCommand(rawTask) == null) return true
    return !expectedPackageName.isNullOrBlank() &&
        !observedPackageName.isNullOrBlank() &&
        expectedPackageName.equals(observedPackageName, ignoreCase = true)
}
