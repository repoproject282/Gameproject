package com.originalstudio.ps5viewer
import android.app.Activity
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.hardware.usb.UsbDevice
import android.hardware.usb.UsbManager
import android.os.Build
import android.os.Bundle
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

class MainActivity : Activity() {
    private lateinit var usbManager: UsbManager
    private lateinit var status: TextView
    private lateinit var details: TextView
    private lateinit var modeLabel: TextView
    private val prefs by lazy { getSharedPreferences("viewer", MODE_PRIVATE) }
    private val modes = listOf("1080p · 120 FPS", "1080p · 60 FPS", "1440p · 60 FPS", "4K · 30 FPS")
    private var selectedMode = 0
    private val permissionAction by lazy { "$packageName.USB_PERMISSION" }

    private val usbReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            when (intent.action) {
                permissionAction -> {
                    val granted = intent.getBooleanExtra(UsbManager.EXTRA_PERMISSION_GRANTED, false)
                    @Suppress("DEPRECATION")
                    val device = intent.getParcelableExtra<UsbDevice>(UsbManager.EXTRA_DEVICE)
                    if (granted && device != null) showDevice(device, "USB permission granted")
                    else setStatus("USB permission denied", "Allow access to the capture card to continue.")
                }
                UsbManager.ACTION_USB_DEVICE_ATTACHED -> {
                    @Suppress("DEPRECATION")
                    val device = intent.getParcelableExtra<UsbDevice>(UsbManager.EXTRA_DEVICE)
                    if (device != null && isVideoDevice(device)) requestUsbPermission(device) else scanDevices()
                }
                UsbManager.ACTION_USB_DEVICE_DETACHED ->
                    setStatus("Capture card disconnected", "Connect your USB-C HDMI capture card.")
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        enterImmersive()
        usbManager = getSystemService(USB_SERVICE) as UsbManager
        selectedMode = prefs.getInt("mode", 0).coerceIn(modes.indices)
        buildUi()
        val filter = IntentFilter().apply {
            addAction(permissionAction)
            addAction(UsbManager.ACTION_USB_DEVICE_ATTACHED)
            addAction(UsbManager.ACTION_USB_DEVICE_DETACHED)
        }
        if (Build.VERSION.SDK_INT >= 33) registerReceiver(usbReceiver, filter, RECEIVER_NOT_EXPORTED)
        else @Suppress("DEPRECATION") registerReceiver(usbReceiver, filter)
        scanDevices()
    }

    private fun buildUi() {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(32, 24, 32, 24)
            setBackgroundColor(0xFF080B12.toInt())
        }
        fun label(value: String, size: Float, color: Int, bold: Boolean = false) =
            TextView(this).apply {
                text = value; textSize = size; setTextColor(color); gravity = Gravity.CENTER
                if (bold) setTypeface(typeface, android.graphics.Typeface.BOLD)
                setPadding(8, 8, 8, 8)
            }
        root.addView(label("PS5 VIEWER", 27f, 0xFFFFFFFF.toInt(), true))
        status = label("Waiting for capture card", 20f, 0xFF75B9FF.toInt(), true)
        root.addView(status)
        details = label("Connect a USB-C UVC HDMI capture card.", 14f, 0xFFB7C0D0.toInt())
        root.addView(details)
        modeLabel = label("", 15f, 0xFFFFFFFF.toInt(), true)
        root.addView(modeLabel)
        val controls = LinearLayout(this).apply { gravity = Gravity.CENTER }
        controls.addView(Button(this).apply { text = "◀"; setOnClickListener { selectMode(selectedMode - 1) } })
        controls.addView(Button(this).apply { text = "▶"; setOnClickListener { selectMode(selectedMode + 1) } })
        root.addView(controls)
        root.addView(label("Selected mode is a preference, not a confirmed card capability.", 11f, 0xFF78869A.toInt()))
        setContentView(root)
        updateModeLabel()
    }

    private fun selectMode(index: Int) {
        selectedMode = (index + modes.size) % modes.size
        prefs.edit().putInt("mode", selectedMode).apply()
        updateModeLabel()
    }
    private fun updateModeLabel() { modeLabel.text = "Capture preference:  \${modes[selectedMode]}" }
    private fun isVideoDevice(device: UsbDevice): Boolean =
        (0 until device.interfaceCount).any { device.getInterface(it).interfaceClass == 14 } || device.deviceClass == 14

    private fun scanDevices() {
        val device = usbManager.deviceList.values.firstOrNull { isVideoDevice(it) }
        if (device == null) setStatus("Waiting for capture card", "No USB video-class device detected.")
        else if (usbManager.hasPermission(device)) showDevice(device, "Capture card detected")
        else requestUsbPermission(device)
    }

    private fun requestUsbPermission(device: UsbDevice) {
        setStatus("USB permission required", "Android will ask whether PS5 Viewer can access this device.")
        val intent = PendingIntent.getBroadcast(this, 0, Intent(permissionAction).setPackage(packageName),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE)
        usbManager.requestPermission(device, intent)
    }

    private fun showDevice(device: UsbDevice, message: String) {
        setStatus(message, "USB video device: \${device.manufacturerName ?: "Unknown"} \${device.productName ?: ""}\\n" +
            "USB device \${device.deviceId} · \${device.vendorId.toString(16)}:\${device.productId.toString(16)}\\n" +
            "Display refresh: \${windowManager.defaultDisplay.refreshRate.toInt()} Hz\\n" +
            "Preview engine is not connected yet — HDMI video is not being displayed.")
    }
    private fun setStatus(title: String, body: String) {
        if (!::status.isInitialized) return
        status.text = title; details.text = body
    }
    private fun enterImmersive() {
        @Suppress("DEPRECATION")
        window.decorView.systemUiVisibility = View.SYSTEM_UI_FLAG_FULLSCREEN or View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or
            View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY or View.SYSTEM_UI_FLAG_LAYOUT_STABLE or
            View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN or View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
    }
    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) enterImmersive()
    }
    override fun onResume() { super.onResume(); if (::usbManager.isInitialized) scanDevices() }
    override fun onDestroy() {
        try { unregisterReceiver(usbReceiver) } catch (_: IllegalArgumentException) { }
        super.onDestroy()
    }
}
