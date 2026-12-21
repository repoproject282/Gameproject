package com.originalstudio.zerotapai

import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.view.View
import android.view.ViewGroup
import android.text.Editable
import android.text.TextWatcher
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView

/**
 * Small, dependency-free visual system for ZeroTap's native screen.
 * Keeps the first view focused on the task while setup actions stay collapsed.
 */
internal object ZeroTapUiStyle {
    private const val BACKGROUND = 0xFF080D16.toInt()
    private const val SURFACE = 0xFF101B2A.toInt()
    private const val SURFACE_RAISED = 0xFF16263A.toInt()
    private const val BORDER = 0xFF30445D.toInt()
    private const val TEXT = 0xFFF1F5FB.toInt()
    private const val MUTED = 0xFF9AAAC0.toInt()
    private const val BLUE = 0xFF1769D2.toInt()
    private const val BLUE_BORDER = 0xFF63B8FF.toInt()
    private const val RED_SURFACE = 0xFF351D25.toInt()
    private const val RED_BORDER = 0xFF80404B.toInt()
    private const val RED_TEXT = 0xFFFFB8C0.toInt()

    fun apply(
        page: LinearLayout,
        title: TextView,
        status: TextView,
        commandInput: EditText,
        runButton: Button,
        stopButton: Button,
        toolsToggle: Button,
        toolsPanel: LinearLayout,
        resultScroll: ScrollView,
        output: TextView
    ) {
        val density = page.resources.displayMetrics.density
        fun dp(value: Int) = (value * density).toInt()

        val wideLayout = page.resources.configuration.screenWidthDp >= 600
        val horizontalInset = if (wideLayout) 34 else 20
        page.setPadding(dp(horizontalInset), dp(if (wideLayout) 30 else 22), dp(horizontalInset), dp(24))
        page.setBackgroundColor(BACKGROUND)

        title.textSize = if (wideLayout) 34f else 30f
        title.setTextColor(TEXT)
        title.typeface = Typeface.create("sans-serif", Typeface.BOLD)
        title.letterSpacing = -0.02f
        title.setPadding(0, 0, 0, dp(5))

        status.textSize = 12f
        status.minHeight = dp(34)
        status.setTextColor(0xFFB7D0F2.toInt())
        status.typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
        status.background = rounded(SURFACE_RAISED, BORDER, dp(12).toFloat())
        status.setPadding(dp(11), dp(7), dp(11), dp(7))

        val sentinel = ZeroTapSentinelView(page.context).apply {
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                dp(132)
            ).apply { topMargin = dp(10); bottomMargin = dp(10) }
        }
        page.addView(sentinel, page.indexOfChild(commandInput))
        status.addTextChangedListener(object : TextWatcher {
            override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) = Unit
            override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {
                val value = s?.toString()?.lowercase().orEmpty()
                val nextState = when {
                    listOf("error", "failed", "blocked", "warning", "needs attention").any(value::contains) -> ZeroTapSentinelView.State.WARNING
                    listOf("complete", "success", "finished", "done").any(value::contains) -> ZeroTapSentinelView.State.SUCCESS
                    listOf("scan", "read screen", "observ", "analys").any(value::contains) -> ZeroTapSentinelView.State.SCANNING
                    listOf("tap", "swipe", "open", "running", "working", "step", "execut").any(value::contains) -> ZeroTapSentinelView.State.WORKING
                    listOf("think", "loading", "planning", "waiting", "queued").any(value::contains) -> ZeroTapSentinelView.State.THINKING
                    else -> ZeroTapSentinelView.State.IDLE
                }
                sentinel.setAgentState(nextState)
            }
            override fun afterTextChanged(s: Editable?) = Unit
        })

        commandInput.textSize = 16f
        commandInput.setTextColor(TEXT)
        commandInput.setHintTextColor(MUTED)
        commandInput.typeface = Typeface.create("sans-serif", Typeface.NORMAL)
        commandInput.setPadding(dp(15), dp(14), dp(15), dp(14))
        commandInput.background = rounded(SURFACE, BORDER, dp(16).toFloat())
        commandInput.minHeight = dp(if (wideLayout) 124 else 108)
        commandInput.setSelectAllOnFocus(false)
        commandInput.importantForAutofill = View.IMPORTANT_FOR_AUTOFILL_NO
        commandInput.setLineSpacing(dp(2).toFloat(), 1f)

        stylePrimaryButton(runButton, ::dp, BLUE, BLUE_BORDER, TEXT)
        stylePrimaryButton(stopButton, ::dp, RED_SURFACE, RED_BORDER, RED_TEXT)
        runButton.minHeight = dp(56)
        runButton.contentDescription = "Start ZeroTap task"
        stopButton.minHeight = dp(50)
        stopButton.contentDescription = "Stop the current ZeroTap task immediately"

        toolsToggle.minHeight = dp(48)
        toolsToggle.contentDescription = "Show or hide model, project and accessibility setup"
        toolsToggle.setTextColor(0xFFC4D0E0.toInt())
        toolsToggle.textSize = 13f
        toolsToggle.typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
        toolsToggle.background = rounded(SURFACE, BORDER, dp(13).toFloat())

        toolsPanel.setPadding(dp(12), dp(10), dp(12), dp(10))
        toolsPanel.background = rounded(SURFACE, BORDER, dp(16).toFloat())
        styleNestedViews(toolsPanel, ::dp)

        output.textSize = 14f
        output.setTextColor(0xFFDCE5F1.toInt())
        output.typeface = Typeface.create("sans-serif", Typeface.NORMAL)
        output.setPadding(dp(16), dp(15), dp(16), dp(15))
        output.background = rounded(SURFACE, BORDER, dp(16).toFloat())
        output.minHeight = dp(if (wideLayout) 150 else 132)
        output.setLineSpacing(dp(3).toFloat(), 1.04f)
        output.setTextIsSelectable(true)
        output.contentDescription = "ZeroTap activity log. Text can be selected and copied."
        resultScroll.setBackgroundColor(android.graphics.Color.TRANSPARENT)
        resultScroll.clipToPadding = false

        addSectionLabel(page, "YOUR TASK", page.indexOfChild(commandInput), ::dp)
        val resultIndex = page.indexOfChild(resultScroll)
        addSectionLabel(page, "ACTIVITY", resultIndex, ::dp)

        setTopMargin(commandInput, dp(6))
        setTopMargin(runButton, dp(12))
        setTopMargin(stopButton, dp(7))
        setTopMargin(toolsToggle, dp(14))
        setTopMargin(toolsPanel, dp(6))
        setTopMargin(resultScroll, dp(7))
    }

    private fun stylePrimaryButton(
        button: Button,
        dp: (Int) -> Int,
        fill: Int,
        stroke: Int,
        foreground: Int
    ) {
        button.isAllCaps = false
        button.textSize = 15f
        button.typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
        button.setTextColor(foreground)
        button.background = rounded(fill, stroke, dp(15).toFloat())
        button.setPadding(dp(14), dp(10), dp(14), dp(10))
        button.elevation = dp(1).toFloat()
    }

    private fun styleNestedViews(parent: ViewGroup, dp: (Int) -> Int) {
        for (index in 0 until parent.childCount) {
            val child = parent.getChildAt(index)
            when (child) {
                is Button -> {
                    child.isAllCaps = false
                    child.textSize = 13f
                    child.typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
                    child.setTextColor(0xFFD4DFEE.toInt())
                    child.background = rounded(SURFACE_RAISED, BORDER, dp(11).toFloat())
                    child.minHeight = dp(44)
                }
                is EditText -> {
                    child.setTextColor(TEXT)
                    child.setHintTextColor(MUTED)
                    child.background = rounded(SURFACE_RAISED, BORDER, dp(12).toFloat())
                }
                is TextView -> {
                    child.setTextColor(0xFFB8C7D9.toInt())
                }
                is ViewGroup -> styleNestedViews(child, dp)
            }
        }
    }

    private fun addSectionLabel(
        page: LinearLayout,
        label: String,
        index: Int,
        dp: (Int) -> Int
    ) {
        val caption = TextView(page.context).apply {
            text = label
            textSize = 10f
            letterSpacing = 0.12f
            setTextColor(0xFF91A2B8.toInt())
            typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
            setPadding(dp(2), dp(7), 0, dp(5))
        }
        page.addView(caption, index.coerceIn(0, page.childCount))
    }

    private fun setTopMargin(view: View, margin: Int) {
        val params = view.layoutParams as? LinearLayout.LayoutParams ?: return
        params.topMargin = margin
        view.layoutParams = params
    }

    private fun rounded(fill: Int, stroke: Int, radius: Float): GradientDrawable =
        GradientDrawable().apply {
            setColor(fill)
            cornerRadius = radius
            setStroke(1, stroke)
        }
}
