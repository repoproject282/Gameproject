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
