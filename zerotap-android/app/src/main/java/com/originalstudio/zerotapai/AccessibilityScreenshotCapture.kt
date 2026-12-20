package com.originalstudio.zerotapai

import android.accessibilityservice.AccessibilityService
import android.graphics.Bitmap
import android.os.Build
import android.view.Display
import java.util.concurrent.Executor

/**
 * Android 11+ accessibility screenshot capture.
 *
 * The returned bitmap is owned by the caller and must be recycled when no
 * longer needed. Failure is explicit; this helper never fabricates a frame.
 */
object AccessibilityScreenshotCapture {

    sealed class Result {
        data class Success(
            val bitmap: Bitmap,
            val width: Int,
            val height: Int,
            val capturedAtMillis: Long,
            val foregroundPackage: String?
        ) : Result()

        data class Failure(
            val message: String,
            val errorCode: Int? = null
        ) : Result()
    }

    fun capture(
        service: AccessibilityService?,
        callbackExecutor: Executor,
        callback: (Result) -> Unit
    ) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            callbackExecutor.execute {
                callback(
                    Result.Failure(
                        "Accessibility screenshots require Android 11 (API 30) or newer. " +
                            "No screenshot was captured; use an explicitly consented MediaProjection fallback."
                    )
                )
            }
            return
        }

        if (service == null) {
            callbackExecutor.execute {
                callback(Result.Failure("Accessibility service is not connected."))
            }
            return
        }

        val zeroTapService = service as? ZeroTapAccessibilityService
        if (zeroTapService == null) {
            callbackExecutor.execute {
                callback(Result.Failure("Screenshot denied: unexpected accessibility service."))
            }
            return
        }

        if (!zeroTapService.isVisualCaptureAllowed()) {
            callbackExecutor.execute {
                callback(
                    Result.Failure(
                        "Screenshot blocked: the active screen is unavailable, unverifiable, " +
                            "or protected by ZeroTap's purchase/payment safety policy."
                    )
                )
            }
            return
        }

        try {
            service.takeScreenshot(
                Display.DEFAULT_DISPLAY,
                callbackExecutor,
                object : AccessibilityService.TakeScreenshotCallback() {
                    override fun onSuccess(
                        screenshot: AccessibilityService.ScreenshotResult
                    ) {
                        val hardwareBuffer = screenshot.hardwareBuffer
                        var hardwareBitmap: Bitmap? = null
                        try {
                            hardwareBitmap = Bitmap.wrapHardwareBuffer(
                                hardwareBuffer,
                                screenshot.colorSpace
                            )
                            if (hardwareBitmap == null) {
                                callback(
                                    Result.Failure(
                                        "Android returned a frame but bitmap conversion failed."
                                    )
                                )
                                return
                            }

                            val softwareBitmap = hardwareBitmap.copy(
                                Bitmap.Config.ARGB_8888,
                                false
                            )
                            if (softwareBitmap == null) {
                                callback(
                                    Result.Failure(
                                        "Could not create a CPU-readable screenshot bitmap."
                                    )
                                )
                                return
                            }

                            callback(
                                Result.Success(
                                    bitmap = softwareBitmap,
                                    width = softwareBitmap.width,
                                    height = softwareBitmap.height,
                                    capturedAtMillis = System.currentTimeMillis(),
                                    foregroundPackage = zeroTapService.activeVisualPackage()
                                )
                            )
                        } catch (error: Exception) {
                            callback(
                                Result.Failure(
                                    "Screenshot conversion failed: " +
                                        (error.localizedMessage ?: "unknown error")
                                )
                            )
                        } finally {
                            hardwareBitmap?.recycle()
                            hardwareBuffer.close()
                        }
                    }

                    override fun onFailure(errorCode: Int) {
                        val message = when (errorCode) {
                            1 -> "Android reported an internal screenshot error."
                            2 -> "Screenshot request rate was too high."
                            3 -> "The requested display is invalid."
                            4 -> "The requested accessibility window is invalid."
                            5 -> "Screenshot blocked by a secure/protected window."
                            else -> "Android denied or failed screenshot capture."
                        }
                        callback(Result.Failure(message, errorCode))
                    }
                }
            )
        } catch (error: SecurityException) {
            callbackExecutor.execute {
                callback(
                    Result.Failure(
                        "Screenshot permission denied: " +
                            (error.localizedMessage ?: "accessibility capture unavailable")
                    )
                )
            }
        } catch (error: Exception) {
            callbackExecutor.execute {
                callback(
                    Result.Failure(
                        "Screenshot request failed: " +
                            (error.localizedMessage ?: "unknown error")
                    )
                )
            }
        }
    }
}
