package com.originalstudio.zerotapai

import android.content.Context
import java.io.File

/**
 * Build-variant stub: QVAC's native vision runtime is ARM64-only, so the
 * standard flavor remains available for emulator smoke tests.
 */
internal class VisionPsy2Model(
    context: Context,
    modelFile: File,
    projectorFile: File,
) : AutoCloseable {
    fun initialize() {
        throw UnsupportedOperationException("VisionPsy2 requires the ARM64 VisionPsy2 build.")
    }

    fun describeScreen(imageBytes: ByteArray, stillCurrent: () -> Boolean): String =
        throw UnsupportedOperationException("VisionPsy2 is not included in the standard build.")

    fun cancelCurrentInference() = Unit

    override fun close() = Unit

    companion object {
        const val isSupported = false

        @Volatile
        var active: VisionPsy2Model? = null
            private set
    }
}
