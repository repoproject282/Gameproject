package com.originalstudio.aistudio

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.Rect
import android.os.Build
import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtEpDevice
import ai.onnxruntime.OrtHardwareDevice
import ai.onnxruntime.OrtSession
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.roundToInt

/**
 * Local-only ONNX Runtime + Qualcomm QNN bootstrap.
 *
 * Provider discovery is a capability check, not proof that a generative model
 * has executed on the NPU. A model-specific session and inference benchmark
 * are still required before reporting NPU acceleration as verified.
 */
class OfflineAiRuntime(context: Context) {
    private val appContext = context.applicationContext
    private val environment: OrtEnvironment by lazy { OrtEnvironment.getEnvironment() }
    private var activeSession: OrtSession? = null
    private var activeOptions: OrtSession.SessionOptions? = null
    private var activeModelPath: String? = null

    data class CheckResult(
        val runtimeVersion: String,
        val qnnRegistered: Boolean,
        val npuDevices: Int,
        val message: String
    )

    fun inspect(): CheckResult {
        if (!Build.SUPPORTED_ABIS.contains("arm64-v8a")) {
            return CheckResult("Unavailable", false, 0, "AI runtime requires a 64-bit ARM Android device.")
        }
        return try {
            if (!ensureQnnRegistered()) {
                return CheckResult(environment.version, false, 0, "ONNX Runtime loaded, but the Qualcomm QNN provider library is missing from this APK.")
            }
            val devices = environment.epDevices
            val qnnDevices = devices.filter { it.epName == QNN_EP_NAME }
            val npuCount = qnnDevices.count { it.device.type == OrtHardwareDevice.OrtHardwareDeviceType.NPU }
            val summary = when {
                npuCount > 0 -> "ONNX Runtime ${environment.version} • QNN provider registered • ${npuCount} NPU device(s) discovered. Model execution still needs validation."
                qnnDevices.isNotEmpty() -> "ONNX Runtime ${environment.version} • QNN provider registered, but no NPU device was reported."
                else -> "ONNX Runtime ${environment.version} loaded, but no QNN execution device was discovered."
            }
            CheckResult(environment.version, qnnDevices.isNotEmpty(), npuCount, summary)
        } catch (error: Throwable) {
            CheckResult("Unavailable", false, 0, "Offline AI runtime check failed: ${error.message ?: error.javaClass.simpleName}")
        }
    }

    @Synchronized
    fun openQnnModel(modelFile: File): OrtSession {
        require(modelFile.isFile && modelFile.extension.equals("onnx", ignoreCase = true)) {
            "Choose a valid ONNX model file."
        }
        require(ensureQnnRegistered()) { "Qualcomm QNN provider is not packaged in this app." }
        val npuDevices: List<OrtEpDevice> = environment.epDevices.filter {
            it.epName == QNN_EP_NAME && it.device.type == OrtHardwareDevice.OrtHardwareDeviceType.NPU
        }
        require(npuDevices.isNotEmpty()) { "No Qualcomm QNN NPU device is available." }

        closeModel()
        val options = OrtSession.SessionOptions()
        try {
            options.addExecutionProvider(npuDevices, emptyMap())
            val session = environment.createSession(modelFile.absolutePath, options)
            activeOptions = options
            activeSession = session
            activeModelPath = modelFile.absolutePath
            return session
        } catch (error: Throwable) {
            options.close()
            throw error
        }
    }

    @Synchronized
    fun runLaMaInpainting(modelFile: File, source: Bitmap, selection: Bitmap): Bitmap {
        require(source.width == selection.width && source.height == selection.height) {
            "Photo and selection mask dimensions do not match."
        }
        val session = if (activeSession == null || activeModelPath != modelFile.absolutePath) {
            openQnnModel(modelFile)
        } else activeSession!!

        require(session.inputNames.containsAll(listOf("image", "mask"))) {
            "This ONNX model does not expose the expected LaMa image and mask inputs."
        }
        require(session.outputNames.contains("painted_image")) {
            "This ONNX model does not expose the expected LaMa painted_image output."
        }

        val size = MODEL_SIZE
        val scale = minOf(size.toFloat() / source.width, size.toFloat() / source.height)
        val scaledWidth = (source.width * scale).roundToInt().coerceIn(1, size)
        val scaledHeight = (source.height * scale).roundToInt().coerceIn(1, size)
        val left = (size - scaledWidth) / 2
        val top = (size - scaledHeight) / 2
        val targetRect = Rect(left, top, left + scaledWidth, top + scaledHeight)

        var inputImage: Bitmap? = null
        var inputMask: Bitmap? = null
        var modelOutput: Bitmap? = null
        var croppedOutput: Bitmap? = null
        var resizedOutput: Bitmap? = null
        var maskedOutput: Bitmap? = null
        try {
            inputImage = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            Canvas(inputImage!!).apply {
                drawColor(Color.BLACK)
                drawBitmap(source, null, targetRect, Paint(Paint.FILTER_BITMAP_FLAG))
            }
            inputMask = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            Canvas(inputMask!!).apply {
                drawColor(Color.BLACK)
                drawBitmap(selection, null, targetRect, Paint(Paint.FILTER_BITMAP_FLAG))
            }

            val pixelCount = size * size
            val imagePixels = IntArray(pixelCount)
            val maskPixels = IntArray(pixelCount)
            inputImage!!.getPixels(imagePixels, 0, size, 0, 0, size, size)
            inputMask!!.getPixels(maskPixels, 0, size, 0, 0, size, size)
            if (maskPixels.none { Color.red(it) > 127 }) {
                throw IllegalArgumentException("Paint a visible selection before running inpainting.")
            }

            val imageBuffer = ByteBuffer.allocateDirect(pixelCount * 3 * 4)
                .order(ByteOrder.nativeOrder()).asFloatBuffer()
            val maskBuffer = ByteBuffer.allocateDirect(pixelCount * 4)
                .order(ByteOrder.nativeOrder()).asFloatBuffer()
            for (pixel in imagePixels) imageBuffer.put(Color.red(pixel) / 255f)
            for (pixel in imagePixels) imageBuffer.put(Color.green(pixel) / 255f)
            for (pixel in imagePixels) imageBuffer.put(Color.blue(pixel) / 255f)
            for (pixel in maskPixels) maskBuffer.put(if (Color.red(pixel) > 127) 1f else 0f)
            imageBuffer.rewind()
            maskBuffer.rewind()

            val imageTensor = OnnxTensor.createTensor(environment, imageBuffer, longArrayOf(1, 3, size.toLong(), size.toLong()))
            val maskTensor = OnnxTensor.createTensor(environment, maskBuffer, longArrayOf(1, 1, size.toLong(), size.toLong()))
            val outputPixels = try {
                imageTensor.use { imageInput ->
                    maskTensor.use { maskInput ->
                        session.run(mapOf("image" to imageInput, "mask" to maskInput)).use { outputs ->
                            val tensor = outputs.get("painted_image") as? OnnxTensor
                                ?: throw IllegalStateException("LaMa returned an unexpected output tensor.")
                            tensor.use {
                                val values = it.floatBuffer
                                val data = FloatArray(pixelCount * 3)
                                values.get(data)
                                val colors = IntArray(pixelCount)
                                for (index in 0 until pixelCount) {
                                    val red = (data[index].coerceIn(0f, 1f) * 255f).roundToInt()
                                    val green = (data[pixelCount + index].coerceIn(0f, 1f) * 255f).roundToInt()
                                    val blue = (data[pixelCount * 2 + index].coerceIn(0f, 1f) * 255f).roundToInt()
                                    colors[index] = Color.rgb(red, green, blue)
                                }
                                colors
                            }
                        }
                    }
                }
            } catch (error: Exception) {
                throw IllegalStateException("LaMa inference failed: ${error.message ?: error.javaClass.simpleName}", error)
            }

            modelOutput = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            modelOutput!!.setPixels(outputPixels, 0, size, 0, 0, size, size)
            croppedOutput = Bitmap.createBitmap(modelOutput!!, left, top, scaledWidth, scaledHeight)
            resizedOutput = if (scaledWidth == source.width && scaledHeight == source.height) {
                croppedOutput
            } else {
                Bitmap.createScaledBitmap(croppedOutput!!, source.width, source.height, true)
            }
            maskedOutput = resizedOutput!!.copy(Bitmap.Config.ARGB_8888, true)
            val maskPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
                xfermode = PorterDuffXfermode(PorterDuff.Mode.DST_IN)
            }
            Canvas(maskedOutput!!).drawBitmap(selection, null, Rect(0, 0, source.width, source.height), maskPaint)
            maskPaint.xfermode = null
            val finalImage = source.copy(Bitmap.Config.ARGB_8888, true)
            Canvas(finalImage).drawBitmap(maskedOutput!!, 0f, 0f, null)
            return finalImage
        } finally {
            inputImage?.recycle()
            inputMask?.recycle()
            modelOutput?.recycle()
            if (croppedOutput != null && croppedOutput !== modelOutput) croppedOutput?.recycle()
            if (resizedOutput != null && resizedOutput !== croppedOutput && resizedOutput !== modelOutput) resizedOutput?.recycle()
            maskedOutput?.recycle()
        }
    }

    private fun ensureQnnRegistered(): Boolean {
        val qnnLibrary = File(appContext.applicationInfo.nativeLibraryDir, "libonnxruntime_providers_qnn.so")
        if (!qnnLibrary.isFile) return false
        synchronized(registrationLock) {
            if (!qnnRegistered) {
                environment.registerExecutionProviderLibrary(QNN_REGISTRATION_NAME, qnnLibrary.absolutePath)
                qnnRegistered = true
            }
        }
        return true
    }

    @Synchronized
    fun inspectModel(modelFile: File): String {
        val session = openQnnModel(modelFile)
        val inputs = session.inputInfo.entries.joinToString(separator = "\n") { "${it.key}: ${it.value.info}" }
        val outputs = session.outputInfo.entries.joinToString(separator = "\n") { "${it.key}: ${it.value.info}" }
        return "LaMa ONNX model opened with a QNN NPU-capable session. Actual operator placement is not yet verified.\nInputs:\n$inputs\nOutputs:\n$outputs\nNo image inference has been run yet."
    }

    @Synchronized
    fun closeModel() {
        activeSession?.close()
        activeSession = null
        activeModelPath = null
        activeOptions?.close()
        activeOptions = null
    }

    companion object {
        private val registrationLock = Any()
        @Volatile private var qnnRegistered = false
        private const val QNN_REGISTRATION_NAME = "AIStudioQNN"
        private const val QNN_EP_NAME = "QNNExecutionProvider"
        private const val MODEL_SIZE = 512
    }
}
