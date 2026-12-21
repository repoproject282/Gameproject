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
            setPadding(18, 18, 18, 18)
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
            setPadding(0, 6, 0, 10)
        }
        root.addView(statusView)

        val buttons = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
        }
        buttons.addView(actionButton("Copy report") { copyReport() }, LinearLayout.LayoutParams(0, 48, 1f))
        buttons.addView(actionButton("Refresh") { refreshReport() }, LinearLayout.LayoutParams(0, 48, 1f))
        buttons.addView(actionButton("Clear") { confirmClear() }, LinearLayout.LayoutParams(0, 48, 1f))
        root.addView(buttons)

        val note = TextView(this).apply {
            text = "The trace records visible GPT prompts/reply fragments, ZeroTap status, retries, parser state and action verification. It does not record private chain-of-thought or send data anywhere."
            textSize = 11f
            setTextColor(0xFF91A0B5.toInt())
            setPadding(0, 8, 0, 10)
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
            reportView.text = ZeroTapDiagnosticsLog.buildReport(application)
        }, 180L)
    }

    private fun copyReport() {
        (application as? ZeroTapDiagnosticsApplication)?.captureNow()
        handler.postDelayed({
            val report = ZeroTapDiagnosticsLog.buildReport(application)
            val clipboard = getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
            clipboard.setPrimaryClip(ClipData.newPlainText("ZeroTap diagnostic report", report))
            Toast.makeText(this, "Diagnostic report copied", Toast.LENGTH_SHORT).show()
        }, 220L)
    }

    private fun confirmClear() {
        AlertDialog.Builder(this)
            .setTitle("Clear diagnostic history?")
            .setMessage("This deletes the locally stored ZeroTap diagnostic report. It does not change your project or app settings.")
            .setNegativeButton("Cancel", null)
            .setPositiveButton("Clear") { _, _ ->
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
