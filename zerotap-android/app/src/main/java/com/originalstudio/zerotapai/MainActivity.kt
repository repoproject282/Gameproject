package com.originalstudio.zerotapai

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.provider.Settings
import android.speech.RecognizerIntent
import android.view.Gravity
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast
import java.util.Locale

class MainActivity : Activity() {
    private lateinit var status: TextView
    private lateinit var command: TextView

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(28, 36, 28, 36)
            setBackgroundColor(0xFF090B12.toInt())
        }
        val title = TextView(this).apply {
            text = "ZEROTAP AI"
            textSize = 28f
            setTextColor(0xFF77A9FF.toInt())
        }
        status = TextView(this).apply {
            text = "Your assistant. Your device. Your control."
            textSize = 15f
            setTextColor(0xFFE5E9F2.toInt())
            setPadding(0, 18, 0, 24)
        }
        command = TextView(this).apply {
            text = "Say a command to get started."
            textSize = 17f
            setTextColor(0xFFFFFFFF.toInt())
            setPadding(0, 12, 0, 20)
        }
        root.addView(title)
        root.addView(status)
        root.addView(command)
        root.addView(actionButton("Enable accessibility controls") {
            startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
        })
        root.addView(actionButton("Allow floating assistant") {
            if (!Settings.canDrawOverlays(this)) {
                startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName")))
            } else toast("Overlay permission is already enabled")
        })
        root.addView(actionButton("Speak a command") { startVoiceInput() })
        root.addView(actionButton("Open Android settings") {
            startActivity(Intent(Settings.ACTION_SETTINGS))
        })
        setContentView(root)
    }

    private fun actionButton(label: String, action: () -> Unit) = Button(this).apply {
        text = label
        isAllCaps = false
        setOnClickListener { action() }
    }

    private fun startVoiceInput() {
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, Locale.getDefault())
            putExtra(RecognizerIntent.EXTRA_PROMPT, "What should I do?")
        }
        try { startActivityForResult(intent, VOICE_REQUEST) }
        catch (_: Exception) { toast("No speech recognition service is available") }
    }

    @Deprecated("Legacy activity result used for broad Android compatibility")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == VOICE_REQUEST && resultCode == RESULT_OK) {
            val spoken = data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)?.firstOrNull()
            if (!spoken.isNullOrBlank()) {
                command.text = "Heard: $spoken"
                handleSafeCommand(spoken)
            }
        }
    }

    private fun handleSafeCommand(raw: String) {
        val text = raw.lowercase(Locale.getDefault())
        when {
            text.contains("go back") || text == "back" -> {
                ZeroTapAccessibilityService.instance?.performGlobalAction(
                    android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_BACK
                ) ?: toast("Enable ZeroTap accessibility controls first")
            }
            text.contains("go home") || text == "home" -> {
                ZeroTapAccessibilityService.instance?.performGlobalAction(
                    android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_HOME
                ) ?: toast("Enable ZeroTap accessibility controls first")
            }
            text.startsWith("open ") -> openApp(text.removePrefix("open ").trim())
            else -> toast("MVP: try “go back”, “go home”, or “open [app name]”.")
        }
    }

    private fun openApp(label: String) {
        val pm = packageManager
        val candidates = pm.getInstalledApplications(0)
        val match = candidates.firstOrNull {
            pm.getApplicationLabel(it).toString().equals(label, ignoreCase = true)
        }
        val launch = match?.let { pm.getLaunchIntentForPackage(it.packageName) }
        if (launch != null) startActivity(launch) else toast("Couldn't find an app named $label")
    }

    private fun toast(message: String) = Toast.makeText(this, message, Toast.LENGTH_LONG).show()

    companion object { private const val VOICE_REQUEST = 4102 }
}
