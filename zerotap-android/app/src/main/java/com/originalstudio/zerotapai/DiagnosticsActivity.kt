package com.originalstudio.zerotapai

import android.app.Activity
import android.app.AlertDialog
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast

/** A separate launcher screen for reviewing and copying the local ZeroTap trace. */
class DiagnosticsActivity : Activity() {
    private val handler = Handler(Looper.getMainLooper())
    private lateinit var reportView: TextView
    private lateinit var statusView: TextView
    private lateinit var copyButton: Button

    private val refreshRunnable = object : Runnable {
        override fun run() {
            refreshReport()
            handler.postDelayed(this, 1500L)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.TOP
            setPadding(dp(16), dp(16), dp(16), dp(16))
            setBackgroundColor(0xFF090B12.toInt())
        }
        root.addView(TextView(this).apply {
            text = "ZeroTap Diagnostics"
            textSize = 25f
            setTextColor(0xFF8AB8FF.toInt())
        })
        statusView = TextView(this).apply {
            text = "Local diagnostic trace • refreshes automatically"
            textSize = 12f
            setTextColor(0xFFB9C7DA.toInt())
            setPadding(0, dp(6), 0, dp(8))
        }
        root.addView(statusView)

        // Keep the most useful action large, full-width and directly below the title.
        copyButton = actionButton("COPY FULL DIAGNOSTIC LOG") { copyReport() }.apply {
            textSize = 15f
            minHeight = dp(60)
            setPadding(dp(8), dp(8), dp(8), dp(8))
        }
        root.addView(copyButton, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT, dp(60)
        ))

        val buttons = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
        }
        buttons.addView(actionButton("Refresh log") { refreshReport() }, LinearLayout.LayoutParams(0, dp(48), 1f))
        buttons.addView(actionButton("Clear history") { confirmClear() }, LinearLayout.LayoutParams(0, dp(48), 1f))
        root.addView(buttons, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT, dp(48)
        ).apply { topMargin = dp(6) })

        val note = TextView(this).apply {
            text = "Full report includes timestamped GPT handoff state, visible prompt/reply evidence, app state, activity events, retries and errors. It is redacted and stays on this device unless you choose to copy and share it. Private model reasoning is not recorded."
            textSize = 11f
            setTextColor(0xFF91A0B5.toInt())
            setPadding(0, dp(8), 0, dp(10))
        }
        root.addView(note)

        val scroll = ScrollView(this).apply {
            isFillViewport = true
            setBackgroundColor(0xFF111A27.toInt())
        }
        reportView = TextView(this).apply {
            textSize = 11f
            setTextColor(0xFFE5E9F2.toInt())
            setPadding(12, 12, 12, 12)
            setTextIsSelectable(true)
            text = "Loading diagnostic report…"
        }
        scroll.addView(reportView)
        root.addView(scroll, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f
        ))
        setContentView(root)
        refreshReport()
    }

    override fun onResume() {
        super.onResume()
        handler.removeCallbacks(refreshRunnable)
        handler.post(refreshRunnable)
    }

    override fun onPause() {
        handler.removeCallbacks(refreshRunnable)
        super.onPause()
    }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()

    private fun actionButton(label: String, action: () -> Unit): Button =
        Button(this).apply {
            text = label
            textSize = 12f
            isAllCaps = false
            setOnClickListener { action() }
        }

    private fun refreshReport() {
        (application as? ZeroTapDiagnosticsApplication)?.captureNow()
        statusView.text = "Recording locally • updated automatically • no network upload"
        handler.postDelayed({
            reportView.text = buildDiagnosticReport()
        }, 180L)
    }

    private fun buildDiagnosticReport(): String {
        val app = application as? ZeroTapDiagnosticsApplication
        return runCatching { app?.diagnosticLoggerV2?.exportReport() }
            .getOrNull()
            ?.takeIf { it.isNotBlank() }
            ?: ZeroTapDiagnosticsLog.buildReport(application)
    }

    private fun copyReport() {
        if (!copyButton.isEnabled) return
        copyButton.isEnabled = false
        statusView.text = "Preparing the latest full diagnostic log…"
        (application as? ZeroTapDiagnosticsApplication)?.captureNow()
        handler.postDelayed({
            try {
                val report = buildDiagnosticReport()
                val clipboard = getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                clipboard.setPrimaryClip(ClipData.newPlainText("ZeroTap full diagnostic log", report))
                reportView.text = report
                statusView.text = "Full diagnostic log copied • ${report.length} characters"
                Toast.makeText(this, "Full diagnostic log copied", Toast.LENGTH_SHORT).show()
            } catch (error: Exception) {
                statusView.text = "Could not copy the diagnostic log: ${error.javaClass.simpleName}"
                Toast.makeText(this, "Could not copy diagnostic log", Toast.LENGTH_SHORT).show()
            } finally {
                copyButton.isEnabled = true
            }
        }, 350L)
    }

    private fun confirmClear() {
        AlertDialog.Builder(this)
            .setTitle("Clear diagnostic history?")
            .setMessage("This deletes the locally stored ZeroTap diagnostic report. It does not change your project or app settings.")
            .setNegativeButton("Cancel", null)
            .setPositiveButton("Clear") { _, _ ->
                runCatching { (application as? ZeroTapDiagnosticsApplication)?.diagnosticLoggerV2?.clear() }
                ZeroTapDiagnosticsLog.clear(application)
                reportView.text = "Diagnostic history cleared. New events will be recorded automatically."
                Toast.makeText(this, "Diagnostic history cleared", Toast.LENGTH_SHORT).show()
            }
            .show()
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        super.onDestroy()
    }
}
