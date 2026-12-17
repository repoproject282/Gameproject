package com.originalstudio.ps5viewer

import android.Manifest
import android.app.Activity
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.hardware.usb.UsbDevice
import android.hardware.usb.UsbDeviceConnection
import android.hardware.usb.UsbManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.Surface
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import com.mikimn.droiduvc.StreamMode
import com.mikimn.droiduvc.UvcCamera
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

class MainActivity : Activity() {
    private lateinit var usb: UsbManager
    private lateinit var preview: GpuPreviewView
    private lateinit var status: TextView
    private lateinit var detail: TextView
    private lateinit var modeText: TextView
    private lateinit var demoButton: Button
    private lateinit var worker: ExecutorService
    private val main = Handler(Looper.getMainLooper())
    private val permissionAction get() = packageName + ".USB_PERMISSION"
    @Volatile private var camera: UvcCamera? = null
    @Volatile private var connection: UsbDeviceConnection? = null
    @Volatile private var outputSurface: Surface? = null
    private var modes: List<StreamMode> = emptyList()
    private var modeIndex = 0
    private var currentDeviceId = -1
    @Volatile private var demoMode = true
    @Volatile private var streamGeneration = 0L

    private val receiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            when (intent.action) {
                permissionAction -> {
                    val granted = intent.getBooleanExtra(UsbManager.EXTRA_PERMISSION_GRANTED, false)
                    @Suppress("DEPRECATION")
                    val device = intent.getParcelableExtra<UsbDevice>(UsbManager.EXTRA_DEVICE)
                    if (granted && device != null) openUvc(device)
                    else showStatus("USB permission denied", "Allow access to the capture card in Android.")
                }
                UsbManager.ACTION_USB_DEVICE_ATTACHED -> scanUsb()
                UsbManager.ACTION_USB_DEVICE_DETACHED -> {
                    @Suppress("DEPRECATION")
                    val device = intent.getParcelableExtra<UsbDevice>(UsbManager.EXTRA_DEVICE)
                    if (device == null || device.deviceId == currentDeviceId) {
                        closeUvc()
                        showStatus("Capture card disconnected", "Connect a USB-C UVC HDMI capture card.")
                    }
                }
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        immersive()
        usb = getSystemService(USB_SERVICE) as UsbManager
        worker = Executors.newSingleThreadExecutor()
        buildUi()
        val filter = IntentFilter().apply {
            addAction(permissionAction)
            addAction(UsbManager.ACTION_USB_DEVICE_ATTACHED)
            addAction(UsbManager.ACTION_USB_DEVICE_DETACHED)
        }
        if (Build.VERSION.SDK_INT >= 33) registerReceiver(receiver, filter, RECEIVER_NOT_EXPORTED)
        else {
            @Suppress("DEPRECATION")
            registerReceiver(receiver, filter)
        }
    }

    private fun buildUi() {
        val root = FrameLayout(this).apply { setBackgroundColor(0xFF05070B.toInt()) }
        preview = GpuPreviewView(this, { surface ->
            outputSurface = surface
            if (!demoMode) startStream()
        }, { fps ->
            detail.text = if (demoMode) {
                "SIMULATED GPU DEMO · " + fps + " render FPS · Display: " +
                    windowManager.defaultDisplay.refreshRate.toInt() + " Hz"
            } else {
                "GPU-rendered preview: " + fps + " FPS · Display: " +
                    windowManager.defaultDisplay.refreshRate.toInt() + " Hz"
            }
        })
        preview.setDemoMode(true)
        root.addView(preview, FrameLayout.LayoutParams(-1, -1))
        val panel = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(18, 10, 18, 10)
            setBackgroundColor(0xCC080D17.toInt())
        }
        panel.addView(text("PS5 VIEWER", 19f, 0xFFFFFFFF.toInt(), true))
        status = text("Waiting for capture card", 16f, 0xFF79BDFF.toInt(), true)
        detail = text("Connect a USB-C UVC HDMI capture card.", 12f, 0xFFD0D8E5.toInt())
        modeText = text("Capture modes appear after connection.", 12f, 0xFFFFFFFF.toInt())
        panel.addView(status)
        panel.addView(detail)
        panel.addView(modeText)
        panel.addView(Button(this).apply {
            text = "Remote Play · No capture card"
            setOnClickListener { openRemotePlay() }
        })
        val buttons = LinearLayout(this).apply { gravity = Gravity.CENTER }
        buttons.addView(Button(this).apply { text = "Previous"; setOnClickListener { changeMode(-1) } })
        buttons.addView(Button(this).apply { text = "Next"; setOnClickListener { changeMode(1) } })
        var sharpenEnabled = true
        buttons.addView(Button(this).apply {
            text = "Sharpen: ON"
            setOnClickListener {
                sharpenEnabled = !sharpenEnabled
                text = if (sharpenEnabled) "Sharpen: ON" else "Sharpen: OFF"
                preview.setSharpening(sharpenEnabled)
            }
        })
        demoButton = Button(this).apply {
            text = "Demo: ON"
            setOnClickListener { toggleDemoMode() }
        }
        buttons.addView(demoButton)
        panel.addView(buttons)
        status.text = "DEMO MODE · SIMULATED SIGNAL"
        detail.text = "Animated GPU test scene — not a live PS5 feed."
        modeText.text = "Demo scene · 16:9 preview pipeline"
        root.addView(panel, FrameLayout.LayoutParams(-1, -2, Gravity.TOP))
        setContentView(root)
    }

    private fun openRemotePlay() {
        val launchIntent = packageManager.getLaunchIntentForPackage("com.metallic.chiaki")
        if (launchIntent != null) {
            showStatus("Opening Remote Play", "Starting the installed Chiaki-ng client. Pair your DualSense with the phone.")
            launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(launchIntent)
        } else {
            showStatus("Remote Play client needed", "Install the official Chiaki-ng Android app, then return here and tap Remote Play.")
            try {
                startActivity(Intent(Intent.ACTION_VIEW,
                    android.net.Uri.parse("https://github.com/chiaki-ng/chiaki-ng/releases")))
            } catch (_: Exception) {
                showStatus("Could not open download page", "Visit github.com/chiaki-ng/chiaki-ng/releases to find the official Android build.")
            }
        }
    }

    private fun text(value: String, size: Float, color: Int, bold: Boolean = false) =
        TextView(this).apply {
            text = value
            textSize = size
            setTextColor(color)
            gravity = Gravity.CENTER
            if (bold) setTypeface(typeface, android.graphics.Typeface.BOLD)
            setPadding(8, 5, 8, 5)
        }

    private fun showStatus(title: String, message: String) {
        if (!::status.isInitialized) return
        status.text = title
        detail.text = message
    }

    private fun toggleDemoMode() {
        demoMode = !demoMode
        preview.setDemoMode(demoMode)
        demoButton.text = if (demoMode) "Demo: ON" else "Demo: OFF"
        if (demoMode) {
            worker.execute { try { camera?.stop() } catch (_: Exception) {} }
            showStatus("DEMO MODE · SIMULATED SIGNAL",
                "Animated GPU test scene — not a live PS5 feed. Connect a capture card for HDMI input.")
        } else if (camera != null) {
            showStatus("Switching to live HDMI", "Restarting the selected UVC capture mode.")
            startStream()
        } else {
            showStatus("Demo paused", "Connect a USB-C UVC HDMI capture card to show a live PS5 picture.")
        }
    }

    private fun scanUsb() {
        val device = usb.deviceList.values.firstOrNull { d ->
            (0 until d.interfaceCount).any { d.getInterface(it).interfaceClass == 14 }
        }
        if (device == null) {
            if (camera == null) showStatus("Waiting for capture card", "No USB Video Class device detected.")
            return
        }
        if (checkSelfPermission(Manifest.permission.CAMERA) != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(arrayOf(Manifest.permission.CAMERA), 101)
            showStatus("USB video permission required", "Android requires its camera permission to access this USB capture card. The phone's built-in cameras are not used.")
            return
        }
        if (camera != null && currentDeviceId == device.deviceId) return
        if (usb.hasPermission(device)) openUvc(device) else {
            showStatus("USB permission required", "Android will ask to allow access to this capture card.")
            val pi = PendingIntent.getBroadcast(this, 0, Intent(permissionAction).setPackage(packageName),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE)
            usb.requestPermission(device, pi)
        }
    }

    private fun openUvc(device: UsbDevice) {
        currentDeviceId = device.deviceId
        showStatus("Opening capture card", "Reading the card's supported resolutions and frame rates.")
        worker.execute {
            val conn = usb.openDevice(device) ?: run {
                main.post { showStatus("Could not open capture card", "Android refused the USB connection.") }
                return@execute
            }
            val uvc = try {
                UvcCamera.open(conn.fileDescriptor)
            } catch (e: Exception) {
                conn.close()
                main.post { showStatus("Could not initialise UVC", e.message ?: "UVC initialisation failed.") }
                return@execute
            }
            try {
                val foundModes = uvc.supportedModes()
                val product = uvc.info.product ?: device.productName ?: "USB video device"
                main.post {
                    if (isFinishing || currentDeviceId != device.deviceId) {
                        worker.execute { uvc.close(); conn.close() }
                        return@post
                    }
                    connection = conn
                    camera = uvc
                    demoMode = false
                    preview.setDemoMode(false)
                    demoButton.text = "Demo: OFF"
                    modes = foundModes.sortedWith(compareByDescending<StreamMode> { it.width * it.height }.thenByDescending { it.fps })
                    if (modes.isEmpty()) {
                        closeUvc()
                        showStatus("No renderable modes", "This card exposes no supported MJPEG or YUYV stream modes. Try a UVC-compatible capture card.")
                        return@post
                    }
                    val savedW = getPreferences(MODE_PRIVATE).getInt("w", 1920)
                    val savedH = getPreferences(MODE_PRIVATE).getInt("h", 1080)
                    val savedF = getPreferences(MODE_PRIVATE).getInt("f", 120)
                    modeIndex = modes.indexOfFirst { it.width == savedW && it.height == savedH && it.fps == savedF }
                    if (modeIndex < 0) {
                        // Prefer the requested 1440p60-class experience, then 1080p120.
                        // These are preferences only: the device's enumerated modes remain authoritative.
                        modeIndex = modes.indexOfFirst {
                            it.width >= 2560 && it.height >= 1440 && it.fps >= 60
                        }
                        if (modeIndex < 0) {
                            modeIndex = modes.indexOfFirst {
                                it.width >= 1920 && it.height >= 1080 && it.fps >= 120
                            }
                        }
                        if (modeIndex < 0) {
                            val hd = modes.indices.filter {
                                modes[it].width >= 1920 && modes[it].height >= 1080
                            }
                            modeIndex = if (hd.isNotEmpty()) hd.maxByOrNull {
                                modes[it].fps.toLong() * modes[it].width * modes[it].height
                            }!! else 0
                        }
                    }
                    updateModeText()
                    showStatus("Capture card ready", product + " · " + modes.size + " modes found")
                    startStream()
                }
            } catch (e: Exception) {
                try { uvc.close() } catch (_: Exception) {}
                try { conn.close() } catch (_: Exception) {}
                main.post {
                    if (currentDeviceId == device.deviceId) {
                        currentDeviceId = -1
                        showStatus("Could not open capture card", e.message ?: "UVC initialisation failed.")
                    }
                }
            }
        }
    }

    private fun updateModeText() {
        if (modes.isEmpty()) return
        val m = modes[modeIndex]
        modeText.text = "Mode " + (modeIndex + 1) + "/" + modes.size + ": " +
            m.width + "×" + m.height + " @ " + m.fps + " FPS · " + m.format
    }

    private fun changeMode(delta: Int) {
        if (modes.isEmpty()) return
        modeIndex = (modeIndex + delta + modes.size) % modes.size
        val m = modes[modeIndex]
        getPreferences(MODE_PRIVATE).edit().putInt("w", m.width).putInt("h", m.height).putInt("f", m.fps).apply()
        updateModeText()
        startStream()
    }

    private fun startStream() {
        val generation = ++streamGeneration
        val active = camera ?: return
        val target = outputSurface ?: return
        val selected = modes.getOrNull(modeIndex) ?: return
        preview.setVideoSize(selected.width, selected.height)
        showStatus("Starting GPU preview", "Requesting " + selected.width + "×" + selected.height + " @ " + selected.fps + " FPS with adjustable sharpening.")
        worker.execute {
            try {
                if (generation != streamGeneration || camera !== active) return@execute
                active.stop()
                if (generation != streamGeneration || camera !== active) return@execute
                val actual = active.start(target, selected)
                if (generation != streamGeneration || camera !== active) {
                    try { active.stop() } catch (_: Exception) {}
                    return@execute
                }
                main.post {
                    if (generation == streamGeneration && camera === active) {
                        showStatus("LIVE PREVIEW", "Negotiated input: " + actual.width + "×" + actual.height +
                            " @ " + actual.fps + " FPS · " + actual.format + ". Measuring received frames…")
                    }
                }
            } catch (e: Exception) {
                main.post {
                    if (generation == streamGeneration && camera === active)
                        showStatus("Preview could not start", e.message ?: "The selected mode was rejected.")
                }
            }
        }
    }

    private fun closeUvc() {
        ++streamGeneration
        val oldCamera = camera
        val oldConnection = connection
        camera = null
        connection = null
        outputSurface = null
        currentDeviceId = -1
        modes = emptyList()
        demoMode = true
        if (::preview.isInitialized) preview.setDemoMode(true)
        if (::demoButton.isInitialized) demoButton.text = "Demo: ON"
        worker.execute {
            try { oldCamera?.stop(); oldCamera?.close() } catch (_: Exception) {}
            try { oldConnection?.close() } catch (_: Exception) {}
        }
    }


    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, results: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, results)
        if (requestCode == 101) {
            if (results.firstOrNull() == PackageManager.PERMISSION_GRANTED) scanUsb()
            else showStatus("Camera permission denied", "Grant permission to use a USB UVC capture card.")
        }
    }

    private fun immersive() {
        @Suppress("DEPRECATION")
        window.decorView.systemUiVisibility = View.SYSTEM_UI_FLAG_FULLSCREEN or View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or
            View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY or View.SYSTEM_UI_FLAG_LAYOUT_STABLE or
            View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN or View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
    }
    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) immersive()
    }
    override fun onPause() {
        closeUvc()
        preview.onPause()
        super.onPause()
    }
    override fun onResume() {
        super.onResume()
        if (::preview.isInitialized) {
            preview.onResume()
            outputSurface = preview.inputSurface
        }
        if (::usb.isInitialized) scanUsb()
    }
    override fun onDestroy() {
        try { unregisterReceiver(receiver) } catch (_: IllegalArgumentException) {}
        closeUvc()
        preview.onPause()
        worker.shutdown()
        super.onDestroy()
    }
}
