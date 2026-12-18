package com.originalstudio.aistudio

import android.content.Context
import android.os.Build
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtEpDevice
import ai.onnxruntime.OrtHardwareDevice
import ai.onnxruntime.OrtSession
import java.io.File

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
            return session
        } catch (error: Throwable) {
            options.close()
            throw error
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
        activeOptions?.close()
        activeOptions = null
    }

    companion object {
        private val registrationLock = Any()
        @Volatile private var qnnRegistered = false
        private const val QNN_REGISTRATION_NAME = "AIStudioQNN"
        private const val QNN_EP_NAME = "QNNExecutionProvider"
    }
}
